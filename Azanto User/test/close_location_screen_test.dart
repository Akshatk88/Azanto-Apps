import 'package:azanto/taxi/features/misc/presentation/widgets/pop_when_location_ready.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  /// A Home guarded like the real one, with a location screen pushed on top.
  /// Returns how many times Home's back guard has fired, and the screen context.
  Future<({int Function() homeBackPresses, BuildContext screen, GoRouter router})>
      pumpLocationScreenOverHome(WidgetTester tester) async {
    var presses = 0;
    late BuildContext screen;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) presses++;
            },
            child: const SizedBox(),
          ),
        ),
        GoRoute(
          path: '/gps',
          builder: (context, _) {
            screen = context;
            return const SizedBox();
          },
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push('/gps');
    await tester.pumpAndSettle();
    return (homeBackPresses: () => presses, screen: screen, router: router);
  }

  testWidgets('a second plain maybePop reaches Home back guard', (tester) async {
    final app = await pumpLocationScreenOverHome(tester);

    Navigator.of(app.screen).maybePop();
    await tester.pump();
    Navigator.of(app.screen).maybePop();
    await tester.pumpAndSettle();

    expect(app.homeBackPresses(), 1);
  });

  testWidgets('closing twice leaves Home back guard alone', (tester) async {
    final app = await pumpLocationScreenOverHome(tester);

    closeLocationScreen(app.screen);
    await tester.pump();
    closeLocationScreen(app.screen);
    await tester.pumpAndSettle();

    expect(app.homeBackPresses(), 0);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, '/');
  });
}
