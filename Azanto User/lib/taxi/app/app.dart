import 'package:flutter/material.dart';
import '../../src/core/utils/app_text_scale.dart';
import '../../src/presentation/branding/theme_color_provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers/theme_provider.dart';
import '../core/theme/app_theme.dart';
import '../features/home/presentation/location_guard.dart';
import '../features/home/presentation/no_driver_watcher.dart';
import '../features/home/presentation/shared_location_handler.dart';
import '../features/profile/application/locale_provider.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';

class _AppScrollBehavior extends ScrollBehavior {
  const _AppScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

class TaxiUserApp extends ConsumerWidget {
  const TaxiUserApp({super.key, this.backButtonDispatcher});

  /// Child of the host (food) router's dispatcher, so Android back pops taxi
  /// screens first and only falls through to the host at the taxi root.
  final BackButtonDispatcher? backButtonDispatcher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched, not read: choosing a language anywhere in the app rebuilds
    // every screen in that language without a restart.
    final locale = ref.watch(appLocaleProvider);
    // Rebuild the taxi theme when the rider picks another brand colour.
    ref.watch(themeColorProvider);

    return MaterialApp.router(
      title: 'Azanto',
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      scrollBehavior: const _AppScrollBehavior(),
      // Unpacked rather than routerConfig so a child back dispatcher can be
      // supplied (the two are mutually exclusive).
      routeInformationProvider: appRouter.routeInformationProvider,
      routeInformationParser: appRouter.routeInformationParser,
      routerDelegate: appRouter.routerDelegate,
      backButtonDispatcher: backButtonDispatcher,
      // Taxi screens use plain sizes while Food uses .sp, so without this the
      // same fontSize renders a different size in each. Applied once here so
      // every taxi screen matches Food.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: appTextScaler()),
        child: LocationGuard(
          child: SharedLocationHandler(
            child: NoDriverWatcher(child: child ?? const SizedBox.shrink()),
          ),
        ),
      ),
    );
  }
}
