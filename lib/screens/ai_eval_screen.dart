import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ai/book_tools.dart';
import '../ai/eval.dart';
import '../ai/price_agent.dart';

/// Runs the Track B evaluation set inside the app, against the real Gemini
/// model, and shows the pass rate. Listings come from a fixed fixture file,
/// so the expected price ranges do not change.
class AiEvalScreen extends StatefulWidget {
  const AiEvalScreen({super.key});

  @override
  State<AiEvalScreen> createState() => _AiEvalScreenState();
}

class _CaseRun {
  final EvalCase evalCase;
  final EvalVerdict verdict;
  final AgentResult result;

  _CaseRun(this.evalCase, this.verdict, this.result);
}

class _AiEvalScreenState extends State<AiEvalScreen> {
  final List<_CaseRun> _runs = <_CaseRun>[];
  int _total = 0;
  bool _running = false;
  String? _error;

  int get _passed => _runs.where((r) => r.verdict.passed).length;

  Future<void> _runAll() async {
    setState(() {
      _running = true;
      _error = null;
      _runs.clear();
    });
    try {
      final cases = parseEvalCases(
        await rootBundle.loadString('assets/eval/track_b_eval.json'),
      );
      final fixture = FixtureListingSource.fromJsonString(
        await rootBundle.loadString('assets/eval/listings_fixture.json'),
      );
      final agent = PriceAgent(listings: fixture);
      if (!mounted) {
        return;
      }
      setState(() => _total = cases.length);

      for (final c in cases) {
        final result = await agent.ask(c.question);
        final verdict = checkCase(
          c,
          EvalOutcome(
            minPrice: result.minPrice,
            maxPrice: result.maxPrice,
            answerText: result.rawText,
            toolNames: result.toolCalls.map((t) => t.name).toList(),
            error: result.error,
          ),
        );
        if (!mounted) {
          return;
        }
        setState(() => _runs.add(_CaseRun(c, verdict, result)));
        // Stay under the free-tier requests-per-minute limit.
        await Future<void>.delayed(const Duration(seconds: 4));
      }
    } catch (e) {
      _error = 'Evaluation failed: $e';
    }
    if (mounted) {
      setState(() => _running = false);
    }
  }

  String _resultsJson() {
    return const JsonEncoder.withIndent('  ').convert(<String, Object?>{
      'date': DateTime.now().toIso8601String(),
      'model': kGeminiModel,
      'passed': _passed,
      'total': _runs.length,
      'cases': _runs
          .map(
            (r) => <String, Object?>{
              'id': r.evalCase.id,
              'category': r.evalCase.category,
              'passed': r.verdict.passed,
              'reasons': r.verdict.reasons,
              'tools': r.result.toolCalls.map((t) => t.name).toList(),
              'answer': r.result.rawText,
            },
          )
          .toList(),
    });
  }

  Future<void> _copyResults() async {
    await Clipboard.setData(ClipboardData(text: _resultsJson()));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Results copied as JSON.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final done = _runs.length;
    final rate = done == 0 ? 0 : _passed * 100 / done;
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI evaluation (Track B)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            tooltip: 'Copy results',
            onPressed: done == 0 ? null : _copyResults,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  'Pass rate: $_passed / $done'
                  '${done == 0 ? '' : ' (${rate.toStringAsFixed(0)}%)'}'
                  '${_total > 0 && done < _total ? '  ·  running $done/$_total' : ''}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                const Text('Model: $kGeminiModel · fixture listings'),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _running ? null : _runAll,
                  child: Text(_running ? 'Running...' : 'Run evaluation'),
                ),
                if (_error != null) Text(_error!),
              ],
            ),
          ),
          if (_running) const LinearProgressIndicator(),
          Expanded(
            child: ListView.builder(
              itemCount: _runs.length,
              itemBuilder: (context, index) {
                final run = _runs[index];
                return ListTile(
                  dense: true,
                  leading: Icon(
                    run.verdict.passed ? Icons.check_circle : Icons.cancel,
                    color: run.verdict.passed ? Colors.green : Colors.red,
                  ),
                  title: Text('${run.evalCase.id} · ${run.evalCase.category}'),
                  subtitle: Text(
                    run.verdict.passed
                        ? run.result.explanation
                        : run.verdict.reasons.join('; '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
