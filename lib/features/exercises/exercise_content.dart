import 'dart:convert';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../core/app_assets.dart';
import '../../data/material_cache.dart';
import '../../core/localization.dart';
import '../../core/responsive_layout.dart';
import '../../models.dart';
import 'quiz_question.dart';
import 'table_exercise.dart';

class ExerciseContent extends StatelessWidget {
  const ExerciseContent({
    required this.lessonId,
    required this.exercise,
    required this.isTeacher,
    super.key,
  });

  final String lessonId;
  final StemExercise exercise;
  final bool isTeacher;

  @override
  Widget build(BuildContext context) {
    return switch (exercise.type) {
      ExerciseType.diagram || ExerciseType.rebus => _ExerciseImage(
          lessonId: lessonId,
          exercise: exercise,
        ),
      ExerciseType.text => _TextExercise(
          text: exercise.text('text'),
          questions: exercise.stringList('questions'),
          image: exercise.data.containsKey('imageExt') ||
                  exercise.text('imageData').isNotEmpty
              ? _ExerciseImage(lessonId: lessonId, exercise: exercise)
              : null,
        ),
      ExerciseType.homework => _HomeworkExercise(
          lessonId: lessonId,
          exercise: exercise,
          isTeacher: isTeacher,
        ),
      ExerciseType.video => _VideoExercise(
          url: exercise.text('youtubeUrl'),
          questions: exercise.stringList('questions'),
        ),
      ExerciseType.table => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (exercise.text('text').isNotEmpty) ...[
              Text(exercise.text('text')),
              const SizedBox(height: 12),
            ],
            TableExercise(
              key: ValueKey('$lessonId/${exercise.id}'),
              columns: exercise.stringList('columns'),
              rows: exercise.stringList('rows'),
              values: exercise.stringList('dataToFill'),
            ),
          ],
        ),
      ExerciseType.interactiveQuiz => _QuizExercise(
          questions: exercise.objectList('questions'),
        ),
      ExerciseType.connect => _ConnectExercise(
          key: ValueKey('$lessonId/${exercise.id}'), exercise: exercise),
      ExerciseType.unknown => const SizedBox.shrink(),
    };
  }
}

class _ExerciseImage extends StatelessWidget {
  const _ExerciseImage({required this.lessonId, required this.exercise});
  final String lessonId;
  final StemExercise exercise;

  Widget _image() {
    final encoded = exercise.text('imageData');
    return encoded.isNotEmpty
        ? Image.memory(base64Decode(encoded),
            fit: BoxFit.contain,
            semanticLabel: exercise.text('imageAlt', fallback: exercise.label))
        : FutureBuilder<Uint8List>(
            future: MaterialCache.readBytes(AppAssets.exerciseImage(
              lessonId: lessonId,
              exerciseId: exercise.id,
              extension: exercise.text('imageExt', fallback: 'png'),
            )),
            builder: (context, snapshot) => snapshot.hasData
                ? Image.memory(snapshot.requireData,
                    fit: BoxFit.contain,
                    semanticLabel:
                        exercise.text('imageAlt', fallback: exercise.label))
                : snapshot.hasError
                    ? const Center(
                        child: Icon(Icons.image_not_supported, size: 48))
                    : const SizedBox(height: 48),
          );
  }

  void _zoom(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => _ImageViewer(image: _image()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (exercise.type != ExerciseType.text &&
            exercise.text('text').isNotEmpty) ...[
          Text(exercise.text('text')),
          const SizedBox(height: 12),
        ],
        InkWell(
          onTap: () => _zoom(context),
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .75),
            child: Center(child: _image()),
          ),
        ),
        TextButton.icon(
          onPressed: () => _zoom(context),
          icon: const Icon(Icons.zoom_in),
          label: Text(AppStrings.get('zoomImage')),
        ),
        if (exercise.type != ExerciseType.text)
          ...exercise.stringList('questions').indexed.map((entry) => ListTile(
                leading: CircleAvatar(child: Text('${entry.$1 + 1}')),
                title: Text(entry.$2),
                contentPadding: EdgeInsets.zero,
              )),
      ],
    );
  }
}

class _ImageViewer extends StatefulWidget {
  const _ImageViewer({required this.image});
  final Widget image;

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  final _transform = TransformationController();

  void _zoom(double factor) {
    final scale =
        (_transform.value.getMaxScaleOnAxis() * factor).clamp(1.0, 6.0);
    _transform.value = Matrix4.diagonal3Values(scale, scale, 1);
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          leading: const CloseButton(),
          title: Text(AppStrings.get('image'),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
                tooltip: AppStrings.get('zoomOut'),
                onPressed: () => _zoom(1 / 1.5),
                icon: const Icon(Icons.remove)),
            IconButton(
                tooltip: AppStrings.get('zoomIn'),
                onPressed: () => _zoom(1.5),
                icon: const Icon(Icons.add)),
          ],
        ),
        body: LayoutBuilder(builder: (context, constraints) {
          return InteractiveViewer(
            transformationController: _transform,
            alignment: Alignment.center,
            minScale: 1,
            maxScale: 6,
            trackpadScrollCausesScale: true,
            child: SizedBox(
              width: constraints.maxWidth,
              height: constraints.maxHeight,
              child: widget.image,
            ),
          );
        }),
      ),
    );
  }
}

class _TextExercise extends StatelessWidget {
  const _TextExercise(
      {required this.text, required this.questions, this.image});
  final String text;
  final List<String> questions;
  final Widget? image;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text),
        if (image != null) ...[
          const SizedBox(height: 12),
          image!,
        ],
        ...questions.indexed.map((entry) => ListTile(
              leading: CircleAvatar(child: Text('${entry.$1 + 1}')),
              title: Text(entry.$2),
              contentPadding: EdgeInsets.zero,
            )),
      ],
    );
  }
}

class _VideoExercise extends StatelessWidget {
  const _VideoExercise({required this.url, required this.questions});
  final String url;
  final List<String> questions;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EmbeddedYoutubeVideo(url: url),
        ...questions.indexed.map((entry) => ListTile(
              leading: CircleAvatar(child: Text('${entry.$1 + 1}')),
              title: Text(entry.$2),
              contentPadding: EdgeInsets.zero,
            )),
      ],
    );
  }
}

class EmbeddedYoutubeVideo extends StatefulWidget {
  const EmbeddedYoutubeVideo({required this.url, super.key});
  final String url;

  @override
  State<EmbeddedYoutubeVideo> createState() => _EmbeddedYoutubeVideoState();
}

class _EmbeddedYoutubeVideoState extends State<EmbeddedYoutubeVideo> {
  YoutubePlayerController? _controller;

  @override
  void initState() {
    super.initState();
    final id = YoutubePlayerController.convertUrlToId(widget.url);
    if (id != null) {
      _controller = YoutubePlayerController.fromVideoId(
        videoId: id,
        params: const YoutubePlayerParams(
          showFullscreenButton: true,
          showControls: true,
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return Text(widget.url);
    return YoutubePlayer(controller: controller, aspectRatio: 16 / 9);
  }
}

class _HomeworkExercise extends StatelessWidget {
  const _HomeworkExercise({
    required this.lessonId,
    required this.exercise,
    required this.isTeacher,
  });
  final String lessonId;
  final StemExercise exercise;
  final bool isTeacher;

  Future<void> _download(
    BuildContext context,
    String assetPath,
  ) async {
    try {
      final bytes = await MaterialCache.readBytes(assetPath);
      final fileName = assetPath.split('/').last;
      final isPdf = fileName.toLowerCase().endsWith('.pdf');
      await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: isPdf ? 'application/pdf' : 'application/x-tex',
        dialogTitle: AppStrings.get('saveDiagnosticFile'),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.get('downloadDiagnosticError'))),
      );
    }
  }

  Widget _downloadButton(
    BuildContext context, {
    required String assetPath,
    required String label,
    required IconData icon,
  }) {
    return OutlinedButton.icon(
      onPressed: () => _download(context, assetPath),
      icon: Icon(icon),
      label: Text(label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = exercise.text('imageData').isNotEmpty ||
        exercise.data.containsKey('imageExt');
    final videoUrl = exercise.text('videoUrl');
    final studentPdf = exercise.text('studentPdf');
    final teacherPdf = exercise.text('teacherPdf');
    final attachments = exercise.objectList('attachments');
    final hasDiagnosticFiles = studentPdf.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(exercise.text('text')),
        if (attachments.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final attachment in attachments)
                if (attachment['path'] is String &&
                    (attachment['path'] as String).isNotEmpty)
                  _downloadButton(
                    context,
                    assetPath: attachment['path'] as String,
                    label: attachment['label'] as String? ??
                        (attachment['path'] as String).split('/').last,
                    icon: Icons.download,
                  ),
            ],
          ),
        ],
        if (hasImage) ...[
          const SizedBox(height: 12),
          _ExerciseImage(lessonId: lessonId, exercise: exercise),
        ],
        if (videoUrl.isNotEmpty) ...[
          const SizedBox(height: 12),
          EmbeddedYoutubeVideo(url: videoUrl),
        ],
        if (hasDiagnosticFiles) ...[
          const SizedBox(height: 16),
          Text(
            AppStrings.get('studentVersionNoAnswers'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (studentPdf.isNotEmpty)
                _downloadButton(
                  context,
                  assetPath: studentPdf,
                  label: AppStrings.get('downloadStudentPdf'),
                  icon: Icons.picture_as_pdf,
                ),
            ],
          ),
        ],
        if (isTeacher && teacherPdf.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            AppStrings.get('teacherVersionWithAnswers'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (teacherPdf.isNotEmpty)
                _downloadButton(
                  context,
                  assetPath: teacherPdf,
                  label: AppStrings.get('downloadTeacherPdf'),
                  icon: Icons.lock,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _QuizExercise extends StatelessWidget {
  const _QuizExercise({required this.questions});
  final List<Map<String, dynamic>> questions;

  @override
  Widget build(BuildContext context) {
    return Column(children: questions.map(QuizQuestion.new).toList());
  }
}

class _ConnectExercise extends StatefulWidget {
  const _ConnectExercise({required this.exercise, super.key});
  final StemExercise exercise;

  @override
  State<_ConnectExercise> createState() => _ConnectExerciseState();
}

class _ConnectExerciseState extends State<_ConnectExercise> {
  int? _selectedLeft;
  final _connections = <int, int>{};
  late final List<int> _rightOrder;

  @override
  void initState() {
    super.initState();
    _rightOrder = List.generate(
        widget.exercise.stringList('column2Items').length, (index) => index);
    // Sattolo's shuffle moves every answer away from its original row.
    // Keep original indices for scoring and preserve the order on rebuilds.
    final random = Random();
    for (var i = _rightOrder.length - 1; i > 0; i--) {
      final j = random.nextInt(i);
      final previous = _rightOrder[i];
      _rightOrder[i] = _rightOrder[j];
      _rightOrder[j] = previous;
    }
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.exercise.stringList('column1Items');
    final right = widget.exercise.stringList('column2Items');
    final complete = _connections.length == left.length && left.isNotEmpty;
    final correct =
        _connections.entries.where((entry) => entry.key == entry.value).length;
    final columns = [
      _column(left, true, complete),
      const Padding(
        padding: EdgeInsets.all(8),
        child: Icon(Icons.compare_arrows),
      ),
      _column(right, false, complete),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.exercise.text('text')),
        Text(AppStrings.get(
          complete && _selectedLeft == null
              ? 'connectComplete'
              : _selectedLeft == null
                  ? 'connectChooseFirst'
                  : 'connectChooseSecond',
        )),
        Text(AppStrings.get('connectPairHint')),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, constraints) {
          if (widget.exercise.text('display') == 'vertical' ||
              constraints.maxWidth / readingScale(context) < 580) {
            return Column(children: columns);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: columns[0]),
            columns[1],
            Expanded(child: columns[2]),
          ]);
        }),
        if (complete)
          Text('${AppStrings.get('correctPairs')}: $correct / ${left.length}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
        if (_connections.isNotEmpty || _selectedLeft != null)
          TextButton.icon(
            onPressed: () => setState(() {
              _connections.clear();
              _selectedLeft = null;
            }),
            icon: const Icon(Icons.restart_alt),
            label: Text(AppStrings.get('connectReset')),
          ),
      ],
    );
  }

  Widget _column(List<String> items, bool isLeft, bool complete) {
    return Column(
      children: (isLeft
              ? items.indexed
              : _rightOrder.map((index) => (index, items[index])))
          .map((entry) {
        final connectedLeft = isLeft
            ? entry.$1
            : _connections.entries
                .where((connection) => connection.value == entry.$1)
                .firstOrNull
                ?.key;
        final connected =
            connectedLeft == null ? null : _connections[connectedLeft];
        final isCorrect =
            complete && connected != null && connectedLeft == connected;
        final isWrong = complete && connected != null && !isCorrect;
        return Card(
          color: isCorrect
              ? Colors.green.shade100
              : isWrong
                  ? Colors.red.shade100
                  : isLeft && _selectedLeft == entry.$1
                      ? Colors.blue.shade100
                      : null,
          child: ListTile(
            key: ValueKey('connect-${isLeft ? 'left' : 'right'}-${entry.$1}'),
            leading: connected == null
                ? null
                : CircleAvatar(child: Text('${connectedLeft! + 1}')),
            title: Text(entry.$2),
            trailing: isLeft && _selectedLeft == entry.$1
                ? const Icon(Icons.touch_app)
                : isCorrect
                    ? const Icon(Icons.check_circle)
                    : isWrong
                        ? const Icon(Icons.cancel)
                        : connected != null
                            ? const Icon(Icons.link)
                            : null,
            onTap: () => setState(() {
              if (isLeft) {
                _selectedLeft = _selectedLeft == entry.$1 ? null : entry.$1;
              } else if (_selectedLeft != null) {
                _connections.removeWhere((_, value) => value == entry.$1);
                _connections[_selectedLeft!] = entry.$1;
                _selectedLeft = null;
              }
            }),
          ),
        );
      }).toList(),
    );
  }
}
