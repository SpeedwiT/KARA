import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'providers/app_provider.dart';
import 'theme/kara/kara_theme.dart';
import 'theme/kara/kara_colors.dart';
import 'screens/kara_splash_screen.dart';
import 'screens/kara_login_screen.dart';
import 'screens/server_setup_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/vpn/vpn_screen.dart';
import 'screens/wallet/wallet_screen.dart';
import 'screens/classifieds/classifieds_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/home/my_services_screen.dart';
import 'screens/stay/stay_screen.dart';
import 'screens/rates/rates_screen.dart';
import 'screens/ai_chat/ai_chat_screen.dart';
import 'screens/tickets/tickets_screen.dart';
import 'screens/notifications/notifications_screen.dart';
import 'screens/admin/admin_screen.dart';
import 'screens/shop/shop_screen.dart';
import 'screens/shop/my_shop_screen.dart';
import 'screens/media/media_screen.dart';
import 'screens/ads/banner_ads_screen.dart';
import 'services/location_service.dart';

/// When true, bypasses the centered 460px desktop/landscape frame so fullscreen video fills 100% of the screen.
final ValueNotifier<bool> karaFullscreenVideo = ValueNotifier<bool>(false);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final appProvider = AppProvider();
  await appProvider.init();

  runApp(
    ChangeNotifierProvider.value(
      value: appProvider,
      child: const KaraApp(),
    ),
  );
}

class KaraApp extends StatelessWidget {
  const KaraApp({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AppProvider>().isDark;
    final pt = const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _KaraPageTransitionsBuilder(),
        TargetPlatform.iOS: _KaraPageTransitionsBuilder(),
        TargetPlatform.macOS: _KaraPageTransitionsBuilder(),
        TargetPlatform.windows: _KaraPageTransitionsBuilder(),
        TargetPlatform.linux: _KaraPageTransitionsBuilder(),
      },
    );
    return MaterialApp(
      title: 'کارا',
      debugShowCheckedModeBanner: false,
      theme: KaraTheme.light().copyWith(pageTransitionsTheme: pt),
      darkTheme: KaraTheme.dark().copyWith(pageTransitionsTheme: pt),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      themeAnimationDuration: const Duration(milliseconds: 110),
      themeAnimationCurve: Curves.easeOutCubic,
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final appContent = Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        );
        return ValueListenableBuilder<bool>(
          valueListenable: karaFullscreenVideo,
          builder: (_, isFs, __) {
            final isWide = !isFs && mq.size.width > 560;
            if (!isWide) return appContent;
            const frameWidth = 460.0;
            final bgOuter = isDark ? const Color(0xFF070A12) : const Color(0xFFEEF2F7);
        final borderCol = isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFF0F172A).withValues(alpha: 0.10);
        return ColoredBox(
          color: bgOuter,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Subtle ambient desktop framing glow
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0.75, -0.75),
                      radius: 1.1,
                      colors: [
                        const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.14 : 0.08),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-0.75, 0.75),
                      radius: 1.1,
                      colors: [
                        const Color(0xFF7C3AED).withValues(alpha: isDark ? 0.16 : 0.08),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Center(
                child: Container(
                  width: frameWidth,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F1115) : Colors.white,
                    border: Border.symmetric(vertical: BorderSide(color: borderCol, width: 1)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.10),
                        blurRadius: 36,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: MediaQuery(
                    data: mq.copyWith(size: Size(frameWidth, mq.size.height)),
                    child: appContent,
                  ),
                ),
              ),
            ],
          ),
        );
          },
        );
      },
      initialRoute: '/splash',
      routes: {
        '/splash': (_) => const KaraSplashScreen(),
        '/server': (_) => const ServerSetupScreen(),
        '/login': (_) => const KaraLoginScreen(),
        '/home': (_) => const KaraRootShell(),
        '/stay': (_) => const StayScreen(),
        '/rates': (_) => const RatesScreen(),
        '/ai-chat': (_) => const AiChatScreen(),
        '/tickets': (_) => const TicketsScreen(),
        '/notifications': (_) => const NotificationsScreen(),
        '/admin': (_) => const AdminScreen(),
        '/shop': (_) => const ShopScreen(),
        '/my-shop': (_) => const MyShopScreen(),
        '/media': (_) => const MediaScreen(),
        '/my-services': (_) => const MyServicesScreen(),
        '/banner-ads': (_) => const BannerAdsScreen(),
      },
    );
  }
}

class _KaraPageTransitionsBuilder extends PageTransitionsBuilder {
  const _KaraPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final slide = Tween<Offset>(begin: const Offset(-0.06, 0), end: Offset.zero).animate(curved);
    final scale = Tween<double>(begin: 0.985, end: 1.0).animate(curved);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: slide,
        child: ScaleTransition(scale: scale, child: child),
      ),
    );
  }
}

class KaraRootShell extends StatefulWidget {
  const KaraRootShell({super.key});

  @override
  State<KaraRootShell> createState() => _KaraRootShellState();
}

class _KaraRootShellState extends State<KaraRootShell> {
  /// The visible bottom navigation items (mapped to real _screens indices).
  static const _visibleTabs = [
    (index: 0, icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'خانه'),
    (index: 2, icon: Icons.account_balance_wallet_outlined, activeIcon: Icons.account_balance_wallet_rounded, label: 'کیف‌پول'),
    (index: 4, icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'پروفایل'),
  ];

  final _screens = const [
    HomeScreen(),
    VpnScreen(),
    WalletScreen(),
    ClassifiedsScreen(),
    ProfileScreen(),
  ];

  /// The tabs that a guest can open. The rest need an account, so they send the
  /// visitor to the sign-in screen when they are tapped.
  static const _guestTabs = {0, 1, 3};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted) {
          KaraLocationService.instance.requestOnStartup();
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final app = context.watch<AppProvider>();
    final index = app.tabIndex;
    final isGuest = app.isGuest;
    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) {
          final slide = Tween<Offset>(
            begin: const Offset(0, 0.025),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic));
          return FadeTransition(
            opacity: anim,
            child: SlideTransition(position: slide, child: child),
          );
        },
        child: KeyedSubtree(
          key: ValueKey<int>(index),
          child: _screens[index],
        ),
      ),
      extendBody: true,
      bottomNavigationBar: index == 3
          ? null
          : SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: c.isDark
                  ? [const Color(0xFF202530), const Color(0xFF141820)]
                  : [Colors.white, const Color(0xFFF1F5F9)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: c.isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.06),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: c.isDark ? 0.55 : 0.14),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: const Color(0xFFFF6B00).withValues(alpha: c.isDark ? 0.12 : 0.08),
                blurRadius: 18,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: _visibleTabs.map((t) {
              final i = t.index;
              final isSelected = index == i;
              final icon = isSelected ? t.activeIcon : t.icon;
              final label = t.label;

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (isGuest && !_guestTabs.contains(i)) {
                      _askToSignIn();
                      return;
                    }
                    HapticFeedback.selectionClick();
                    context.read<AppProvider>().goTab(i);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutBack,
                    padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
                    decoration: BoxDecoration(
                      gradient: isSelected
                          ? const LinearGradient(
                              colors: [Color(0xFFFF7A1A), Color(0xFFEA580C)],
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                            )
                          : null,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: const Color(0xFFFF6B00).withValues(alpha: 0.45),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedSlide(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutBack,
                          offset: isSelected ? const Offset(0, -0.08) : Offset.zero,
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutBack,
                            scale: isSelected ? 1.14 : 1.0,
                            child: Icon(
                              icon,
                              size: 22,
                              color: isSelected ? Colors.white : c.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontFamilyFallback: const ['Shabnam'],
                            fontSize: isSelected ? 10 : 9.5,
                            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                            color: isSelected ? Colors.white : c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Future<void> _askToSignIn() async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('برای استفاده از این بخش باید وارد حساب خود شوید.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    await Navigator.of(context).pushNamed('/login');
  }
}

class _Tab {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _Tab({required this.icon, required this.activeIcon, required this.label});
}
