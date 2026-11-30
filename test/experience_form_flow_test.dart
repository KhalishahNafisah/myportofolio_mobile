import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myportofolio_mobile/main.dart';
import 'package:myportofolio_mobile/screens/experience_detail_screen.dart';
import 'package:myportofolio_mobile/screens/experience_form.dart';
import 'package:myportofolio_mobile/screens/experience_list_screen.dart';
import 'package:myportofolio_mobile/screens/login_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:provider/provider.dart';

import 'helpers/experience_backend.dart';

Finder field(String label) => find.ancestor(
  of: find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  ),
  matching: find.byType(TextFormField),
);

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> login(WidgetTester tester) async {
  await tester.enterText(field('Username'), 'owner');
  await tester.enterText(field('Password'), 'test-password');
  await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
  await tester.pumpAndSettle();
}

Future<void> fillExperience(WidgetTester tester) async {
  await tester.enterText(field('Judul Pengalaman'), '  Pengalaman baru  ');
  await tester.enterText(
    field('Deskripsi'),
    '  Tersimpan melalui API Django.  ',
  );
}

Future<void> openHomeForm(
  WidgetTester tester,
  ExperienceBackend backend,
) async {
  await tester.pumpWidget(MyApp(apiClient: backend.api));
  await tapText(tester, 'Tambah Pengalaman');
  await login(tester);
  expect(find.byType(ExperienceFormPage), findsOneWidget);
  await fillExperience(tester);
}

AuthState currentAuth(WidgetTester tester, Type page) =>
    tester.element(find.byType(page)).read<AuthState>();

void main() {
  testWidgets('cancelling login keeps the home action protected', (
    tester,
  ) async {
    final backend = ExperienceBackend();
    await tester.pumpWidget(MyApp(apiClient: backend.api));
    await tapText(tester, 'Tambah Pengalaman');
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(ExperienceFormPage), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ExperienceFormPage), findsNothing);
    expect(backend.createdBodies, isEmpty);
  });

  testWidgets('the drawer also requires login before opening the form', (
    tester,
  ) async {
    final backend = ExperienceBackend();
    await tester.pumpWidget(MyApp(apiClient: backend.api));
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Add Experience');
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(ExperienceFormPage), findsNothing);
    expect(backend.createdBodies, isEmpty);
  });

  testWidgets('submitting a directly opened form still requires login', (
    tester,
  ) async {
    final backend = ExperienceBackend();
    final api = backend.api;
    addTearDown(api.close);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api),
          ChangeNotifierProvider(create: (_) => AuthState(api)),
        ],
        child: const MaterialApp(home: ExperienceFormPage()),
      ),
    );
    await fillExperience(tester);
    await tapText(tester, 'Simpan');
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(backend.createdBodies, isEmpty);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('  Pengalaman baru  '), findsOneWidget);
    expect(currentAuth(tester, ExperienceFormPage).isLoggedIn, isFalse);
  });

  testWidgets(
    'saving from the list refreshes that list and preserves its back stack',
    (tester) async {
      final backend = ExperienceBackend();
      await tester.pumpWidget(MyApp(apiClient: backend.api));
      await tapText(tester, 'Lihat Pengalaman');
      expect(find.text('Belum ada pengalaman.'), findsOneWidget);
      await tapText(tester, 'Tambah Pengalaman');
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(ExperienceFormPage), findsNothing);
      await login(tester);
      await fillExperience(tester);
      await tester.enterText(
        field('URL Gambar (opsional)'),
        '  https://example.com/foto.jpg  ',
      );
      final category = find.byType(DropdownButtonFormField<String>);
      await tester.ensureVisible(category);
      await tester.tap(category);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Research').last);
      await tester.pumpAndSettle();
      final endField = field('Waktu Selesai (opsional)');
      await tester.ensureVisible(endField);
      await tester.tap(endField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final selectedDate = tester
          .widget<TextFormField>(endField)
          .controller!
          .text
          .split(' ')
          .first;
      await tapText(tester, 'Simpan');
      expect(find.text('Pengalaman tersimpan'), findsOneWidget);
      final body = backend.createdBodies.single;
      expect(body.keys.toSet(), {
        'title',
        'description',
        'category',
        'thumbnail',
        'ended_at',
      });
      expect(body['title'], 'Pengalaman baru');
      expect(body['description'], 'Tersimpan melalui API Django.');
      expect(body['category'], 'research');
      expect(body['thumbnail'], 'https://example.com/foto.jpg');
      final encodedEnd = body['ended_at'] as String;
      expect(encodedEnd, endsWith('Z'));
      final localEnd = DateTime.parse(encodedEnd).toLocal();
      expect(
        '${localEnd.day}/${localEnd.month}/${localEnd.year}',
        selectedDate,
      );
      expect(backend.createTokens, ['Token token-1']);
      await tapText(tester, 'Lihat daftar');
      expect(find.byType(ExperienceListScreen), findsOneWidget);
      expect(find.text('Pengalaman baru'), findsOneWidget);
      expect(find.text('Research'), findsOneWidget);
      expect(find.text('Selesai'), findsOneWidget);
      expect(backend.readTokens, [null, null]);
      await tapText(tester, 'Pengalaman baru');
      expect(find.byType(ExperienceDetailScreen), findsOneWidget);
      expect(
        find.text('ID: ${backend.experiences.single['id']}'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('MyPortfolio'), findsOneWidget);
      expect(find.byType(ExperienceListScreen), findsNothing);
    },
  );

  testWidgets(
    'saving from home opens the list and logout protects the next form',
    (tester) async {
      final backend = ExperienceBackend();
      await openHomeForm(tester, backend);
      await tapText(tester, 'Simpan');
      expect(find.text('Pengalaman tersimpan'), findsOneWidget);
      expect(backend.createdBodies.single['ended_at'], isNull);
      expect(backend.createdBodies.single['thumbnail'], isEmpty);
      await tapText(tester, 'Lihat daftar');
      expect(find.byType(ExperienceListScreen), findsOneWidget);
      expect(find.text('Pengalaman baru'), findsOneWidget);
      expect(find.text('Masih berlangsung'), findsOneWidget);
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Logout');
      expect(backend.logouts, 1);
      await tapText(tester, 'Tambah Pengalaman');
      expect(find.byType(LoginScreen), findsOneWidget);
    },
  );

  for (final entry in {
    400: 'Data tidak valid.',
    403: 'tidak memiliki izin',
    503: 'HTTP 503',
  }.entries) {
    testWidgets('HTTP ${entry.key} keeps the session and input for a retry', (
      tester,
    ) async {
      final backend = ExperienceBackend()..nextCreateError = entry.key;
      await openHomeForm(tester, backend);
      await tapText(tester, 'Simpan');
      expect(find.byType(ExperienceFormPage), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining(entry.value), findsOneWidget);
      expect(find.text('  Pengalaman baru  '), findsOneWidget);
      expect(currentAuth(tester, ExperienceFormPage).isLoggedIn, isTrue);
      expect(backend.experiences, isEmpty);
      expect(backend.logouts, 0);
      // Tunggu SnackBar selesai agar tidak menutupi tombol Simpan.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await tapText(tester, 'Simpan');
      expect(find.text('Pengalaman tersimpan'), findsOneWidget);
      expect(backend.createTokens, ['Token token-1', 'Token token-1']);
    });
  }

  testWidgets(
    'HTTP 401 clears the session immediately and retries with a new token',
    (tester) async {
      final backend = ExperienceBackend()..nextCreateError = 401;
      await openHomeForm(tester, backend);
      await tapText(tester, 'Simpan');
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(currentAuth(tester, LoginScreen).token, isNull);
      expect(backend.logouts, 0);
      expect(backend.createdBodies.length, 1);
      await login(tester);
      expect(find.text('  Pengalaman baru  '), findsOneWidget);
      expect(backend.createdBodies.length, 1);
      await tapText(tester, 'Simpan');
      expect(find.text('Pengalaman tersimpan'), findsOneWidget);
      expect(backend.createTokens, ['Token token-1', 'Token token-2']);
    },
  );

  testWidgets('cancelling login after HTTP 401 leaves no stale token', (
    tester,
  ) async {
    final backend = ExperienceBackend()..nextCreateError = 401;
    await openHomeForm(tester, backend);
    await tapText(tester, 'Simpan');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(currentAuth(tester, ExperienceFormPage).token, isNull);
    expect(find.text('  Pengalaman baru  '), findsOneWidget);
    await tapText(tester, 'Simpan');
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(backend.createdBodies.length, 1);
    expect(backend.experiences, isEmpty);
  });

  testWidgets(
    'a network failure keeps input and allows saving after reconnection',
    (tester) async {
      final backend = ExperienceBackend()..offline = true;
      await openHomeForm(tester, backend);
      await tapText(tester, 'Simpan');
      expect(
        find.textContaining('Tidak dapat menghubungi server.'),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('  Pengalaman baru  '), findsOneWidget);
      expect(currentAuth(tester, ExperienceFormPage).isLoggedIn, isTrue);
      backend.offline = false;
      await tapText(tester, 'Simpan');
      expect(find.text('Pengalaman tersimpan'), findsOneWidget);
      expect(backend.experiences.length, 1);
    },
  );

  testWidgets(
    'pending submission disables editing and prevents duplicate POSTs',
    (tester) async {
      final backend = ExperienceBackend()..createGate = Completer<void>();
      await openHomeForm(tester, backend);
      await tapText(tester, 'Simpan');
      final save = find.widgetWithText(ElevatedButton, 'Menyimpan...');
      expect(tester.widget<ElevatedButton>(save).onPressed, isNull);
      expect(
        tester.widget<TextFormField>(field('Judul Pengalaman')).enabled,
        isFalse,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byType(DropdownButtonFormField<String>),
            )
            .onChanged,
        isNull,
      );
      await tester.tapAt(tester.getCenter(save));
      await tester.pump();
      expect(backend.createdBodies.length, 1);
      backend.createGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Pengalaman tersimpan'), findsOneWidget);
      expect(backend.experiences.length, 1);
    },
  );
}
