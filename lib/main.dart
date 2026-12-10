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
                supportedLocales: const [
                  Locale('en'),
                  Locale('ur'),
                ],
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
                theme: ThemeData(
                  useMaterial3: true,
                  fontFamily: 'Roboto',
                ),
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
    final outcome = await AuthController.instance.restoreSession();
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

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => target),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(
              color: Color(0xFF4048F5),
              strokeWidth: 2.8,
            ),
            const SizedBox(height: 16),
            Text(
              context.t('Loading Bisonstechs POS…'),
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF6B6B70),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
