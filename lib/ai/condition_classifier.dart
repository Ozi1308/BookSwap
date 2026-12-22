// Track A: our own condition classifier (Like New / Good / Fair), running on
// the phone with LiteRT (TensorFlow Lite). The model is trained with
// ml/track_a/train_condition_classifier.py and copied to assets/models/.
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:flutter_litert/flutter_litert.dart';

const String kConditionModelAsset = 'assets/models/condition_classifier.tflite';
const String kConditionLabelsAsset = 'assets/models/labels.txt';

class ConditionPrediction {
  final String label;
  final double confidence;
  final Map<String, double> probabilities;

  ConditionPrediction(this.label, this.confidence, this.probabilities);
}

class ConditionClassifier {
  Interpreter? _interpreter;
  List<String> _labels = <String>[];
  String? loadError;

  bool get isReady => _interpreter != null;

  /// Loads the model once. If the model file is not in the app yet, the
  /// classifier stays "not ready" and the app keeps working without it.
  Future<void> load() async {
    if (_interpreter != null) {
      return;
    }
    try {
      final labelsText = await rootBundle.loadString(kConditionLabelsAsset);
      _labels = labelsText
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      _interpreter = await Interpreter.fromAsset(kConditionModelAsset);
    } catch (e) {
      loadError = 'Condition model not available: $e';
    }
  }

  /// Returns null if the model is not loaded or the image cannot be read.
  ConditionPrediction? classify(Uint8List imageBytes) {
    final interpreter = _interpreter;
    if (interpreter == null) {
      return null;
    }
    final decoded = img.decodeImage(imageBytes);
    if (decoded == null) {
      return null;
    }
    // Input shape is [1, height, width, 3]. The model rescales 0..255 itself.
    final shape = interpreter.getInputTensor(0).shape;
    final height = shape[1];
    final width = shape[2];
    final resized = img.copyResize(
      decoded,
      width: width,
      height: height,
      interpolation: img.Interpolation.linear,
    );
    final input = List.generate(
      1,
      (_) => List.generate(
        height,
        (y) => List.generate(width, (x) {
          final pixel = resized.getPixel(x, y);
          return <double>[
            pixel.r.toDouble(),
            pixel.g.toDouble(),
            pixel.b.toDouble(),
          ];
        }),
      ),
    );
    final output = List.generate(1, (_) => List.filled(_labels.length, 0.0));
    interpreter.run(input, output);

    final probs = output.first;
    var best = 0;
    for (var i = 1; i < probs.length; i++) {
      if (probs[i] > probs[best]) {
        best = i;
      }
    }
    return ConditionPrediction(
      _labels[best],
      probs[best],
      <String, double>{
        for (var i = 0; i < _labels.length; i++) _labels[i]: probs[i],
      },
    );
  }

  void close() {
    _interpreter?.close();
    _interpreter = null;
  }
}
