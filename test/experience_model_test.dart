import 'package:flutter_test/flutter_test.dart';
import 'package:myportofolio_mobile/models/experience.dart';

import 'fixtures/experience_json.dart';

void main() {
  test('reads every field exposed by the Django experience serializer', () {
    final experience = Experience.fromJson(experienceJson);

    expect(experience.id, experienceJson['id']);
    expect(experience.title, 'Research Assistant café');
    expect(experience.description, experienceJson['description']);
    expect(experience.category, 'research');
    expect(experience.categoryDisplay, 'Research');
    expect(experience.thumbnail, 'https://example.com/work.png');
    expect(experience.startedAt, DateTime.utc(2026, 11, 1, 9, 30));
    expect(experience.endedAt, DateTime.utc(2026, 11, 30, 9));
    expect(experience.isOngoing, isFalse);
    expect(experience.starCount, 3);
    expect(experience.isStarred, isFalse);
  });

  for (final includeNull in [false, true]) {
    test(
      'optional fields support ${includeNull ? 'null' : 'missing'} values',
      () {
        final experience = Experience.fromJson({
          'title': 'Flutter Intern',
          'description': 'Mengembangkan aplikasi mobile.',
          if (includeNull) ...{
            'thumbnail': null,
            'started_at': null,
            'ended_at': null,
            'category_display': null,
            'is_ongoing': null,
            'star_count': null,
            'is_starred': null,
          },
        });

        expect(experience.id, isNull);
        expect(experience.category, 'full-time');
        expect(experience.thumbnail, isEmpty);
        expect(experience.startedAt, isNull);
        expect(experience.endedAt, isNull);
        expect(experience.categoryDisplay, isEmpty);
        expect(experience.isOngoing, isTrue);
        expect(experience.starCount, 0);
        expect(experience.isStarred, isFalse);
      },
    );
  }

  test('POST payload excludes server fields and normalizes dates to UTC', () {
    final experience = Experience.fromJson(experienceJson);

    expect(experience.toJson(), {
      'title': 'Research Assistant café',
      'description': experienceJson['description'],
      'category': 'research',
      'thumbnail': 'https://example.com/work.png',
      'ended_at': '2026-11-30T09:00:00.000Z',
    });
  });

  test('ongoing experience sends null instead of an invalid empty date', () {
    const experience = Experience(
      title: 'Flutter Intern',
      description: 'Mengembangkan aplikasi mobile.',
    );

    expect(experience.toJson()['ended_at'], isNull);
    expect(experience.toJson()['thumbnail'], isEmpty);
    expect(experience.toJson()['category'], 'full-time');
  });

  test('local end time is sent with an explicit UTC timezone', () {
    final localEnd = DateTime(2026, 11, 30, 15, 30);
    final experience = Experience(
      title: 'Flutter Intern',
      description: 'Mengembangkan aplikasi mobile.',
      endedAt: localEnd,
    );

    final encoded = experience.toJson()['ended_at'] as String;
    expect(encoded, endsWith('Z'));
    expect(DateTime.parse(encoded).isAtSameMomentAs(localEnd), isTrue);
  });
}
