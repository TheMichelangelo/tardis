enum LessonFormat {
  all,
  quiz,
  story,
  competition;

  String get jsonValue => name;

  static LessonFormat fromJson(Object? value) {
    if (value == 'flashcards') return LessonFormat.competition;
    return LessonFormat.values.firstWhere(
      (format) => format.name == value,
      orElse: () => LessonFormat.all,
    );
  }
}

enum ExerciseType {
  diagram,
  table,
  text,
  rebus,
  video,
  interactiveQuiz,
  homework,
  connect,
  unknown;

  static ExerciseType fromJson(Object? value) {
    if (value == 'interactive_quiz') return ExerciseType.interactiveQuiz;
    return ExerciseType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => ExerciseType.unknown,
    );
  }
}

class StemClass {
  const StemClass({required this.modules, this.generatedLessons = const []});
  final List<StemModule> modules;
  final List<Map<String, dynamic>> generatedLessons;

  factory StemClass.fromJson(Map<String, dynamic> json) {
    return StemClass(
      modules: _mapList(json['modules'], StemModule.fromJson),
      generatedLessons: _values(json['lessons'])
          .whereType<Map<String, dynamic>>()
          .map(Map<String, dynamic>.from)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'modules': modules.map((module) => module.toJson()).toList(),
        'lessons': generatedLessons,
      };

  StemClass copyWith({
    List<StemModule>? modules,
    List<Map<String, dynamic>>? generatedLessons,
  }) {
    return StemClass(
      modules: modules ?? this.modules,
      generatedLessons: generatedLessons ?? this.generatedLessons,
    );
  }
}

class StemModule {
  const StemModule({
    required this.id,
    required this.title,
    required this.themes,
  });

  final String id;
  final String title;
  final List<StemTheme> themes;

  factory StemModule.fromJson(Map<String, dynamic> json) {
    return StemModule(
      id: _string(json['id']),
      title: _string(json['title']),
      themes: _mapList(json['themes'], StemTheme.fromJson),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'themes': themes.map((theme) => theme.toJson()).toList(),
      };

  StemModule copyWith({List<StemTheme>? themes}) {
    return StemModule(id: id, title: title, themes: themes ?? this.themes);
  }
}

class StemTheme {
  const StemTheme({
    required this.id,
    required this.color,
    required this.lessons,
  });

  final String id;
  final String color;
  final List<StemLesson> lessons;

  factory StemTheme.fromJson(Map<String, dynamic> json) {
    return StemTheme(
      id: _string(json['id']),
      color: _string(json['color'], fallback: '#2563eb'),
      lessons: _mapList(json['lessons'], StemLesson.fromJson),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'color': color,
        'lessons': lessons.map((lesson) => lesson.toJson()).toList(),
      };

  StemTheme copyWith({List<StemLesson>? lessons}) {
    return StemTheme(id: id, color: color, lessons: lessons ?? this.lessons);
  }
}

class StemLesson {
  static const maxExercises = 10;

  const StemLesson({
    required this.id,
    required this.title,
    required this.topic,
    required this.formats,
    required this.exercises,
    this.number,
    this.planWeek,
    this.semester,
  });

  final String id;
  final String title;
  final String topic;
  final List<LessonFormat> formats;
  final List<StemExercise> exercises;
  final int? number;
  // Chronological position in the teaching plan; number stays stable for codes.
  final int? planWeek;
  final int? semester;

  factory StemLesson.fromJson(Map<String, dynamic> json) {
    final exercises = json['exercises'] ?? json['exersices'];
    final id = _string(json['id']);
    return StemLesson(
      id: id,
      number: int.tryParse('${json['number'] ?? ''}'),
      planWeek: int.tryParse('${json['planWeek'] ?? ''}'),
      semester: int.tryParse('${json['semester'] ?? ''}'),
      title: _string(json['title']),
      topic: _string(json['topic']),
      formats: _values(json['formats']).map(LessonFormat.fromJson).toList(),
      exercises: _padExercises(id, _mapList(exercises, StemExercise.fromJson)),
    );
  }

  static List<StemExercise> _padExercises(
      String lessonId, List<StemExercise> exercises) {
    if (exercises.length > maxExercises) {
      throw const FormatException('A lesson can contain at most 10 exercises.');
    }
    return List.unmodifiable([
      ...exercises,
      for (var slot = exercises.length; slot < maxExercises; slot++)
        StemExercise.placeholder(lessonId, slot),
    ]);
  }

  List<StemExercise> get visibleExercises =>
      exercises.where((exercise) => !exercise.isPlaceholder).toList();

  List<StemExercise> exercisesFor(LessonFormat selected) {
    final visible =
        exercises.where((exercise) => exercise.isVisibleFor(selected)).toList();
    return [
      ...visible.where((exercise) => exercise.type != ExerciseType.homework),
      ...visible.where((exercise) => exercise.type == ExerciseType.homework),
    ];
  }

  Set<LessonFormat> get availableFormats => {
        ...formats,
        ...visibleExercises.expand((exercise) => exercise.formats),
      }..remove(LessonFormat.all);

  Map<String, dynamic> toJson() => {
        'id': id,
        if (number != null) 'number': number,
        if (planWeek != null) 'planWeek': planWeek,
        if (semester != null) 'semester': semester,
        'title': title,
        'topic': topic,
        'formats': formats.map((format) => format.jsonValue).toList(),
        'exercises': _padExercises(id, exercises)
            .map((exercise) => exercise.toJson())
            .toList(),
      };

  StemLesson copyWith({List<StemExercise>? exercises, int? number}) {
    return StemLesson(
      id: id,
      number: number ?? this.number,
      planWeek: planWeek,
      semester: semester,
      title: title,
      topic: topic,
      formats: formats,
      exercises: exercises ?? this.exercises,
    );
  }
}

class StemExercise {
  const StemExercise({
    required this.id,
    required this.label,
    required this.type,
    required this.formats,
    required this.data,
  });

  final String id;
  final String label;
  final ExerciseType type;
  final List<LessonFormat> formats;
  final Map<String, dynamic> data;

  factory StemExercise.placeholder(String lessonId, int slot) =>
      StemExercise.fromJson({
        'id': '$lessonId-placeholder-${slot + 1}',
        'label': '',
        'type': 'text',
        'formats': <String>[],
        'isPlaceholder': true,
      });

  bool get isPlaceholder => data['isPlaceholder'] == true;

  factory StemExercise.fromJson(Map<String, dynamic> json) {
    return StemExercise(
      id: _string(json['id']),
      label: _string(json['label']),
      type: ExerciseType.fromJson(json['type']),
      formats: _values(json['formats']).map(LessonFormat.fromJson).toList(),
      data: Map.unmodifiable(json),
    );
  }

  String text(String key, {String fallback = ''}) {
    return _string(data[key], fallback: fallback);
  }

  List<String> stringList(String key) {
    return _values(data[key]).map(_string).toList();
  }

  List<Map<String, dynamic>> objectList(String key) {
    return _values(data[key]).whereType<Map<String, dynamic>>().toList();
  }

  String get solution => text('solution');

  Map<String, dynamic> toJson() => Map<String, dynamic>.from(data)
    ..['id'] = id
    ..['label'] = label
    ..['type'] =
        type == ExerciseType.interactiveQuiz ? 'interactive_quiz' : type.name
    ..['formats'] = formats.map((format) => format.jsonValue).toList();

  bool isVisibleFor(LessonFormat selected) {
    if (isPlaceholder) return false;
    return selected == LessonFormat.all ||
        type == ExerciseType.homework ||
        formats.isEmpty ||
        formats.contains(LessonFormat.all) ||
        formats.contains(selected);
  }
}

List<Object?> _values(Object? value) => value is List ? value : const [];

List<T> _mapList<T>(
  Object? value,
  T Function(Map<String, dynamic>) convert,
) {
  return _values(value).whereType<Map<String, dynamic>>().map(convert).toList();
}

String _string(Object? value, {String fallback = ''}) {
  return value == null ? fallback : '$value';
}
