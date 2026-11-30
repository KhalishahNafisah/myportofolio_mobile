import 'package:json_annotation/json_annotation.dart';

part 'experience.g.dart';

@JsonSerializable(fieldRename: FieldRename.snake)
class Experience {
  const Experience({
    this.id,
    required this.title,
    required this.description,
    this.category = 'full-time',
    this.thumbnail = '',
    this.startedAt,
    this.endedAt,
    this.categoryDisplay = '',
    this.isOngoing = true,
    this.starCount = 0,
    this.isStarred = false,
  });

  factory Experience.fromJson(Map<String, dynamic> json) =>
      _$ExperienceFromJson(json);

  @JsonKey(includeToJson: false)
  final String? id;

  final String title;
  final String description;

  @JsonKey(defaultValue: 'full-time')
  final String category;

  @JsonKey(defaultValue: '')
  final String thumbnail;

  @JsonKey(includeToJson: false)
  final DateTime? startedAt;

  @JsonKey(toJson: _dateTimeToJson)
  final DateTime? endedAt;

  @JsonKey(defaultValue: '', includeToJson: false)
  final String categoryDisplay;

  @JsonKey(defaultValue: true, includeToJson: false)
  final bool isOngoing;

  @JsonKey(defaultValue: 0, includeToJson: false)
  final int starCount;

  @JsonKey(defaultValue: false, includeToJson: false)
  final bool isStarred;

  static const categories = {
    'internship': 'Internship',
    'research': 'Research',
    'volunteer': 'Volunteer',
    'part-time': 'Part-Time',
    'full-time': 'Full-Time',
    'freelance': 'Freelance',
  };

  static String? _dateTimeToJson(DateTime? value) =>
      value?.toUtc().toIso8601String();

  Map<String, dynamic> toJson() => _$ExperienceToJson(this);
}
