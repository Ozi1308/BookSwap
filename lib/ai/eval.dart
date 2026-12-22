// Track B evaluation: test cases with expected answers and the checks that
// decide pass / fail. Pure Dart, so the checks themselves are unit tested.
import 'dart:convert';

class EvalCase {
  final String id;
  final String category;
  final String question;

  /// Tools that must have been called, e.g. ["searchSimilarListings"].
  final List<String> mustCallTools;

  /// Expected range from the fixture listings (exact match), or null.
  final int? expectedMin;
  final int? expectedMax;

  /// True when the correct answer is "no price" (too little data, off-topic).
  final bool expectNoPrice;

  /// Words that must appear in the answer (title/author/explanation),
  /// case-insensitive.
  final List<String> mustMention;

  EvalCase({
    required this.id,
    required this.category,
    required this.question,
    required this.mustCallTools,
    required this.expectedMin,
    required this.expectedMax,
    required this.expectNoPrice,
    required this.mustMention,
  });

  factory EvalCase.fromJson(Map<String, dynamic> json) {
    final expected = Map<String, dynamic>.from(
      json['expected'] as Map? ?? <String, dynamic>{},
    );
    return EvalCase(
      id: json['id'].toString(),
      category: json['category'].toString(),
      question: json['question'].toString(),
      mustCallTools: List<String>.from(
        expected['mustCallTools'] as List? ?? <dynamic>[],
      ),
      expectedMin: (expected['minPrice'] as num?)?.toInt(),
      expectedMax: (expected['maxPrice'] as num?)?.toInt(),
      expectNoPrice: expected['noPrice'] == true,
      mustMention: List<String>.from(
        expected['mustMention'] as List? ?? <dynamic>[],
      ),
    );
  }
}

List<EvalCase> parseEvalCases(String jsonText) {
  final decoded = jsonDecode(jsonText) as Map<String, dynamic>;
  return (decoded['cases'] as List<dynamic>)
      .map((e) => EvalCase.fromJson(Map<String, dynamic>.from(e as Map)))
      .toList();
}

/// What the agent produced for one case, in a form the checker understands.
class EvalOutcome {
  final num? minPrice;
  final num? maxPrice;
  final String answerText;
  final List<String> toolNames;
  final String? error;

  EvalOutcome({
    required this.minPrice,
    required this.maxPrice,
    required this.answerText,
    required this.toolNames,
    this.error,
  });
}

class EvalVerdict {
  final bool passed;
  final List<String> reasons;

  EvalVerdict(this.passed, this.reasons);
}

EvalVerdict checkCase(EvalCase c, EvalOutcome o) {
  final reasons = <String>[];
  if (o.error != null) {
    reasons.add('error: ${o.error}');
  }
  for (final tool in c.mustCallTools) {
    if (!o.toolNames.contains(tool)) {
      reasons.add('did not call $tool');
    }
  }
  if (c.expectNoPrice) {
    if (o.minPrice != null || o.maxPrice != null) {
      reasons.add('gave a price (${o.minPrice}-${o.maxPrice}) but should not');
    }
  } else if (c.expectedMin != null && c.expectedMax != null) {
    if (o.minPrice?.round() != c.expectedMin ||
        o.maxPrice?.round() != c.expectedMax) {
      reasons.add(
        'range ${o.minPrice}-${o.maxPrice}, expected '
        '${c.expectedMin}-${c.expectedMax}',
      );
    }
  }
  final text = o.answerText.toLowerCase();
  for (final word in c.mustMention) {
    if (!text.contains(word.toLowerCase())) {
      reasons.add('answer does not mention "$word"');
    }
  }
  return EvalVerdict(reasons.isEmpty, reasons);
}
