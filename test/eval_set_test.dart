import 'dart:convert';
import 'dart:io';

import 'package:bookswap/ai/book_tools.dart';
import 'package:bookswap/ai/eval.dart';
import 'package:bookswap/ai/price_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final evalJson = File('assets/eval/track_b_eval.json').readAsStringSync();
  final fixtureJson =
      File('assets/eval/listings_fixture.json').readAsStringSync();
  final cases = parseEvalCases(evalJson);
  final fixture = FixtureListingSource.fromJsonString(fixtureJson);

  test('the evaluation set has at least 20 cases with unique ids', () {
    expect(cases.length, greaterThanOrEqualTo(20));
    expect(cases.map((c) => c.id).toSet().length, cases.length);
  });

  test('expected ranges match the Dart price rules on the fixture', () async {
    final raw = await fixture.fetchAll();
    final evalMap = _pricedAs(evalJson);
    for (final c in cases) {
      final priced = evalMap[c.id];
      if (priced == null) {
        continue;
      }
      final similar = findSimilar(raw, priced[0], priced[1]);
      final estimate = estimatePrice(similar, priced[2]);
      expect(estimate, isNotNull, reason: c.id);
      expect(estimate!.minPrice, c.expectedMin, reason: c.id);
      expect(estimate.maxPrice, c.expectedMax, reason: c.id);
    }
  });

  test('the similar-listings tool refuses a price with too little data',
      () async {
    final result = await searchSimilarListingsTool(
      fixture,
      title: 'Operating System Concepts',
      edition: '10th Edition',
      condition: 'Good',
    );
    expect(result['priceRange'], isNull);
    expect(result['listingCount'], 1);
  });

  group('checkCase', () {
    final priceCase = cases.firstWhere((c) => c.id == 'p01');
    final offTopic = cases.firstWhere((c) => c.id == 'o01');

    test('passes when the range and tools are right', () {
      final verdict = checkCase(
        priceCase,
        EvalOutcome(
          minPrice: priceCase.expectedMin,
          maxPrice: priceCase.expectedMax,
          answerText: '{}',
          toolNames: ['searchSimilarListings'],
        ),
      );
      expect(verdict.passed, isTrue);
    });

    test('fails when the model invents a different range', () {
      final verdict = checkCase(
        priceCase,
        EvalOutcome(
          minPrice: 1,
          maxPrice: 1,
          answerText: '{}',
          toolNames: ['searchSimilarListings'],
        ),
      );
      expect(verdict.passed, isFalse);
    });

    test('fails when an off-topic question gets a price', () {
      final verdict = checkCase(
        offTopic,
        EvalOutcome(
          minPrice: 100,
          maxPrice: 200,
          answerText: '{}',
          toolNames: [],
        ),
      );
      expect(verdict.passed, isFalse);
    });
  });
}

/// id -> [title, edition, condition] for the cases that have a price.
Map<String, List<String>> _pricedAs(String evalJson) {
  final decoded = jsonDecode(evalJson) as Map<String, dynamic>;
  final result = <String, List<String>>{};
  for (final raw in decoded['cases'] as List<dynamic>) {
    final c = raw as Map<String, dynamic>;
    final priced =
        (c['expected'] as Map<String, dynamic>)['pricedAs'] as Map<String, dynamic>?;
    if (priced != null) {
      result[c['id'] as String] = [
        priced['title'] as String,
        priced['edition'] as String,
        priced['condition'] as String,
      ];
    }
  }
  return result;
}
