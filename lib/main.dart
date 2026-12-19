import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/constants/categories.dart';
import 'core/utils/app_logger.dart';
import 'core/utils/money.dart';
import 'core/widgets/startup_state.dart';
import 'features/goals/goal_photo_service.dart';
import 'features/security/pin_lock_screen.dart';
import 'providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final crashLogger = AppLogger('Crash');
  FlutterError.onError = (details) {
    crashLogger.error(
      details.exceptionAsString(),
      error: details.exception,
      stack: details.stack,
    );
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    crashLogger.error('Unhandled platform error', error: error, stack: stack);
    return false;
  };
  await initializeDateFormatting();

  runApp(const ProviderScope(child: MoneyFlowApp()));
}

class MoneyFlowApp extends ConsumerStatefulWidget {
  const MoneyFlowApp({super.key});

  @override
  ConsumerState<MoneyFlowApp> createState() => _MoneyFlowAppState();
}

class _MoneyFlowAppState extends ConsumerState<MoneyFlowApp>
    with WidgetsBindingObserver {
  late final _router = buildRouter();
  bool _unlocked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      final hasPin = ref.read(devicePrefsProvider).valueOrNull?.hasPin ?? false;
      if (hasPin && _unlocked) {
        setState(() => _unlocked = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Eagerly initialize the database and run the first-run initializer
    // (which only ensures a default settings row exists — no demo data).
    ref.watch(recoveredGoalPhotoProvider);
    final dbAsync = ref.watch(databaseProvider);
    final firstRunAsync = ref.watch(firstRunProvider);
    final preference = firstRunAsync.hasValue
        ? ref.watch(settingsProvider).valueOrNull?.themeMode
        : 'system';

    return MaterialApp.router(
      title: 'MoneyFlow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: switch (preference) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      routerConfig: _router,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final overlayStyle = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: isDark
              ? AppColors.surface
              : AppColorsLight.surface,
          systemNavigationBarIconBrightness: isDark
              ? Brightness.light
              : Brightness.dark,
        );

        final content = dbAsync.when(
          data: (_) => firstRunAsync.when(
            data: (_) {
              final prefs = ref.watch(devicePrefsProvider).valueOrNull;
              final locked = prefs != null && prefs.hasPin && !_unlocked;
              if (locked) {
                return PinLockScreen(
                  pinHash: prefs.pinHash!,
                  onUnlocked: () => setState(() => _unlocked = true),
                );
              }
              return CurrencyScope(
                currency:
                    ref.watch(settingsProvider).valueOrNull?.currency ?? 'PHP',
                child: ref
                    .watch(customCategoriesProvider)
                    .when(
                      data: (categories) => CategoryScope(
                        categories: categories,
                        child: child ?? const SizedBox.shrink(),
                      ),
                      loading: () => const StartupLoading(),
                      error: (_, __) => Scaffold(
                        body: Center(
                          child: TextButton(
                            onPressed: () =>
                                ref.invalidate(customCategoriesProvider),
                            child: const Text(
                              'Could not load categories. Retry',
                            ),
                          ),
                        ),
                      ),
                    ),
              );
            },
            loading: () => const StartupLoading(),
            error: (_, __) => StartupFailure(
              onRetry: () {
                ref.invalidate(databaseProvider);
                ref.invalidate(firstRunProvider);
              },
            ),
          ),
          loading: () => const StartupLoading(),
          error: (_, __) => StartupFailure(
            onRetry: () {
              ref.invalidate(databaseProvider);
              ref.invalidate(firstRunProvider);
            },
          ),
        );

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: content,
        );
      },
    );
  }
}
