import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macavela/data/admin_ops_api.dart';
import 'package:macavela/features/admin/admin_dashboard_screen.dart';

void main() {
  testWidgets('RefreshIndicator _reload bitənə qədər göstərilir',
      (tester) async {
    var calls = 0;
    final first = Completer<AdminDashboard>();
    final second = Completer<AdminDashboard>();
    Future<AdminDashboard> loader() {
      calls++;
      return calls == 1 ? first.future : second.future;
    }

    await tester
        .pumpWidget(MaterialApp(home: AdminDashboardScreen(loader: loader)));
    await tester.pump();

    // İlk yükləmə spinner-i qorunur.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    first.complete(const AdminDashboard(totalUsers: 7));
    await tester.pumpAndSettle();
    expect(find.text('7'), findsOneWidget);
    expect(calls, 1);

    // Aşağı dartma yeniləməni başladır.
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(calls, 2);

    // _reload hələ bitməyib: indikator görünür, köhnə məlumat qalır.
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    expect(find.text('7'), findsOneWidget);

    // _reload bitir: indikator gizlənir, yeni məlumat göstərilir.
    second.complete(const AdminDashboard(totalUsers: 9));
    await tester.pumpAndSettle();
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('7'), findsNothing);
  });

  testWidgets('Yeniləmə xətası xəta ekranını göstərir', (tester) async {
    var calls = 0;
    Future<AdminDashboard> loader() {
      calls++;
      if (calls == 1) {
        return Future.value(const AdminDashboard(totalUsers: 7));
      }
      return Future<AdminDashboard>.delayed(
        Duration.zero,
        () => throw Exception('şəbəkə xətası'),
      );
    }

    await tester
        .pumpWidget(MaterialApp(home: AdminDashboardScreen(loader: loader)));
    await tester.pumpAndSettle();
    expect(find.text('7'), findsOneWidget);

    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Dashboard məlumatları yüklənmədi.'), findsOneWidget);
    expect(find.text('Yenidən cəhd et'), findsOneWidget);
  });
}
