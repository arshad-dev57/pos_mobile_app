import 'widgets/brand_art.dart';
import 'dart:async';
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/i18n/locale_controller.dart';
import 'package:bisonstechs_pos_mobile/screens/company_select_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/login_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/open_shif_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/pos_homepage_screen.dart';
import 'package:bisonstechs_pos_mobile/services/stock_alert_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocaleController.instance.load();
  await StockAlertService.instance.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: AuthController.instance),
        ChangeNotifierProvider.value(value: LocaleController.instance),
      ],
      child: ScreenUtilInit(
        designSize: const Size(390, 844),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (context, child) {
          return Consumer<LocaleController>(
            builder: (context, locale, _) {
              return MaterialApp(
                debugShowCheckedModeBanner: false,
                locale: locale.locale,
                supportedLocales: const [Locale('en'), Locale('ur')],
                localizationsDelegates: const [
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                builder: (context, appChild) {
                  return Directionality(
                    textDirection: locale.textDirection,
                    child: appChild ?? const SizedBox.shrink(),
                  );
                },
                theme: ThemeData(useMaterial3: true, fontFamily: 'Roboto'),
                home: child,
              );
            },
          );
        },
        child: const _AuthGate(),
      ),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final splashTime = Future<void>.delayed(const Duration(milliseconds: 1600));
    final outcome = await AuthController.instance.restoreSession();
    await splashTime;
    if (!mounted) return;

    if (outcome == LoginOutcome.openPos || outcome == LoginOutcome.openShift) {
      unawaited(StockAlertService.instance.checkAndNotify());
    }

    late final Widget target;
    switch (outcome) {
      case LoginOutcome.openPos:
        target = PosHomePage.resolveEntryScreen();
        break;
      case LoginOutcome.openShift:
        target = const OpenShiftPage();
        break;
      case LoginOutcome.needsCompany:
        target = const CompanySelectPage();
        break;
      case LoginOutcome.failed:
        target = const SignInPage();
        break;
    }

    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => target));
  }

  @override
  Widget build(BuildContext context) {
    return const SplashScreen();
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      body: TweenAnimationBuilder<double>(
        tween: Tween(begin: reduced ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 1350),
        builder: (context, t, child) {
          final reveal = Curves.easeOutCubic.transform(
            ((t - .18) / .62).clamp(0, 1),
          );
          final orbit = Curves.easeInOutCubic.transform(t);
          return DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                radius: .96,
                colors: [Colors.white, Color(0xFFF4FBFF), Color(0xFFE5F3FF)],
              ),
            ),
            child: CustomPaint(
              painter: CircuitArt(progress: t),
              child: SafeArea(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.scale(
                            scale: .90 + .10 * Curves.easeOutBack.transform(t),
                            child: CustomPaint(
                              painter: MarkOrbit(orbit),
                              child: const Padding(
                                padding: EdgeInsets.all(22),
                                child: BisonMark(158),
                              ),
                            ),
                          ),
                          const SizedBox(height: 26),
                          Transform.translate(
                            offset: Offset(0, 14 * (1 - reveal)),
                            child: Opacity(
                              opacity: reveal,
                              child: const Text(
                                'Bisonstechs POS',
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontSize: 30,
                                  letterSpacing: -1,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF062650),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            width: 64 * orbit,
                            height: 3,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3),
                              gradient: const LinearGradient(
                                colors: [Color(0xFF005BC2), Color(0xFF00DDF3)],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
