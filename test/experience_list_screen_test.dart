import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myportofolio_mobile/main.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/screens/experience_detail_screen.dart';
import 'package:myportofolio_mobile/screens/experience_list_screen.dart';
import 'package:myportofolio_mobile/screens/login_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:provider/provider.dart';

import 'fixtures/experience_json.dart';

http.Response listResponse(List<Map<String, dynamic>> entries) => http.Response(
  jsonEncode(entries),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

ApiClient publicApi(Future<http.Response> Function() respond) {
  final api = ApiClient(
    client: MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/experiences/');
      expect(request.headers.containsKey('authorization'), isFalse);
      return respond();
    }),
    baseUrl: 'http://backend.test',
  );
  addTearDown(api.close);
  return api;
}

Widget listApp(ApiClient api, {ThemeData? theme}) => MultiProvider(
  providers: [
    Provider<ApiClient>.value(value: api),
    ChangeNotifierProvider(create: (_) => AuthState(api)),
  ],
  child: MaterialApp(theme: theme, home: const ExperienceListScreen()),
);

void main() {
  testWidgets('loading is visible and rebuilding does not repeat the request', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    var reads = 0;
    final api = publicApi(() {
      reads++;
      return response.future;
    });
    await tester.pumpWidget(listApp(api));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(reads, 1);

    response.complete(listResponse([experienceJson]));
    await tester.pumpAndSettle();
    expect(find.text('Research Assistant café'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.pumpWidget(listApp(api, theme: ThemeData.dark()));
    await tester.pumpAndSettle();
    expect(find.text('Research Assistant café'), findsOneWidget);
    expect(reads, 1);
  });

  testWidgets('guests can open the public list from home and the drawer', (
    tester,
  ) async {
    var reads = 0;
    final api = publicApi(() async {
      reads++;
      return listResponse([
        {...experienceJson, 'thumbnail': ''},
      ]);
    });
    await tester.pumpWidget(MyApp(apiClient: api));
    await tester.ensureVisible(find.text('Lihat Pengalaman'));
    await tester.tap(find.text('Lihat Pengalaman'));
    await tester.pumpAndSettle();
    expect(find.byType(ExperienceListScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.text('Research'), findsOneWidget);
    expect(find.text('Selesai'), findsOneWidget);

    await tester.tap(find.text('Research Assistant café'));
    await tester.pumpAndSettle();
    expect(find.byType(ExperienceDetailScreen), findsOneWidget);
    expect(find.text(experienceJson['description'] as String), findsOneWidget);
    expect(find.text('Kategori: Research'), findsOneWidget);
    expect(find.text('Status: Selesai'), findsOneWidget);
    expect(find.text('Jumlah star: 3'), findsOneWidget);
    expect(find.text('Status star: Belum ditandai'), findsOneWidget);
    expect(find.text('ID: ${experienceJson['id']}'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(reads, 1);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ExperienceListScreen), findsOneWidget);
    expect(reads, 1);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat Pengalaman').last);
    await tester.pumpAndSettle();
    expect(find.byType(ExperienceListScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(reads, 2);
  });

  testWidgets(
    'Retry and pull-to-refresh work for empty, populated, and failed lists',
    (tester) async {
      var failRead = true;
      var reads = 0;
      final entries = <Map<String, dynamic>>[];
      final api = publicApi(() async {
        reads++;
        return failRead
            ? http.Response('Unavailable', 503)
            : listResponse(entries);
      });
      await tester.pumpWidget(listApp(api));
      await tester.pumpAndSettle();
      expect(find.textContaining('Gagal memuat pengalaman'), findsOneWidget);
      expect(find.text('Coba lagi'), findsOneWidget);

      failRead = false;
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Belum ada pengalaman.'), findsOneWidget);
      expect(reads, 2);

      entries.add(Map<String, dynamic>.from(experienceJson));
      await tester.drag(
        find.text('Belum ada pengalaman.'),
        const Offset(0, 350),
      );
      await tester.pumpAndSettle();
      expect(find.text('Research Assistant café'), findsOneWidget);
      expect(reads, 3);

      failRead = true;
      await tester.drag(
        find.text('Research Assistant café'),
        const Offset(0, 350),
      );
      await tester.pumpAndSettle();
      expect(find.text('Coba lagi'), findsOneWidget);
      expect(find.text('Research Assistant café'), findsNothing);
      expect(reads, 4);
      expect(tester.takeException(), isNull);

      failRead = false;
      await tester.tap(find.byTooltip('Muat ulang pengalaman'));
      await tester.pumpAndSettle();
      expect(find.text('Research Assistant café'), findsOneWidget);
      expect(reads, 5);
    },
  );

  testWidgets(
    'detail shows dates and the image URL even when the image fails',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ExperienceDetailScreen(
            experience: Experience.fromJson(experienceJson),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('URL gambar: https://example.com/work.png'),
        findsOneWidget,
      );
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Gambar tidak dapat dimuat.'), findsOneWidget);
      expect(find.textContaining('Waktu mulai: '), findsOneWidget);
      expect(find.textContaining('Waktu selesai: '), findsOneWidget);
      expect(find.textContaining('Waktu mulai: Tidak tersedia'), findsNothing);
      expect(
        find.textContaining('Waktu selesai: Masih berlangsung'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ongoing detail handles optional fields and long text on a small screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final experience = Experience(
        title: 'Research Assistant ' * 12,
        description: 'Pengalaman penelitian dan pengembangan aplikasi. ' * 30,
        category: 'research',
        isStarred: true,
        starCount: 4,
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.4)),
            child: child!,
          ),
          home: ExperienceDetailScreen(experience: experience),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kategori: Research'), findsOneWidget);
      expect(find.text('Status: Masih berlangsung'), findsOneWidget);
      expect(find.text('Waktu mulai: Tidak tersedia'), findsOneWidget);
      expect(find.text('Waktu selesai: Masih berlangsung'), findsOneWidget);
      expect(find.text('URL gambar: -'), findsOneWidget);
      expect(find.text('Jumlah star: 4'), findsOneWidget);
      expect(find.text('Status star: Ditandai'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      await tester.ensureVisible(find.text('ID: -'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
