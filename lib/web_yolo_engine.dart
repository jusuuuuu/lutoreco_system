import 'dart:js_interop';
import 'dart:typed_data';

@JS('LutoRecoWebYolo.detect')
external JSPromise<JSObject> _detectImage(JSUint8Array bytes);

const Set<String> _supportedIngredients = {
  'chicken',
  'pork',
  'beef',
  'milkfish',
  'tilapia',
  'shrimp',
  'egg',
  'eggplant',
  'sayote',
  'mung beans',
};

const double _confidenceThreshold = 0.40;

Future<List<List<Map<String, dynamic>>>> detectWebPhotos(
  Iterable<Uint8List> photos,
) async {
  final results = <List<Map<String, dynamic>>>[];

  for (final bytes in photos) {
    if (bytes.isEmpty) {
      throw StateError('Cannot detect an empty photograph.');
    }

    final JSObject response;

    try {
      response = await _detectImage(bytes.toJS).toDart
          .timeout(const Duration(seconds: 90));
    } catch (error) {
      throw StateError(
        'Browser ingredient detection failed. '
        'Check your internet connection and try again.',
      );
    }

    final raw = response.dartify();

    if (raw is! Map || raw['success'] != true) {
      throw StateError(
        'The browser detection engine returned an invalid result.',
      );
    }

    final detections = raw['detections'];

    if (detections is! List) {
      throw StateError('Missing browser detection data.');
    }

    final best = <String, double>{};

    for (final item in detections) {
      if (item is! Map) {
        throw StateError('Invalid browser detection record.');
      }

      final name = item['name'];
      final value = item['confidence'];

      if (name is! String ||
          !_supportedIngredients.contains(name) ||
          value is! num) {
        throw StateError('Invalid detected ingredient.');
      }

      final confidence = value.toDouble();

      if (!confidence.isFinite ||
          confidence <= _confidenceThreshold ||
          confidence > 1.0) {
        continue;
      }

      if (confidence > (best[name] ?? 0.0)) {
        best[name] = confidence;
      }
    }

    results.add(
      best.entries
          .map(
            (entry) => <String, dynamic>{
              'ingredient': entry.key,
              'confidence': entry.value,
            },
          )
          .toList(),
    );
  }

  return results;
}
