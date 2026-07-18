@Tags(['live'])
library;

// Live rehearsal harness (T2): runs the REAL GemmaAgent + TripStore against
// the local Ollama server. Excluded from normal `flutter test` runs — invoke
// explicitly with:
//
//   flutter test test/live/rehearsal_test.dart --dart-define=LIVE=true --timeout=none
//
// Requires: ollama serve running on localhost:11434 with gemma4:e4b pulled.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:odyssey/services/gemma_agent.dart';
import 'package:odyssey/services/trip_store.dart';

const bool live = bool.fromEnvironment('LIVE');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // flutter_test blocks real network by default — restore it for this harness.
  HttpOverrides.global = null;

  const questions = [
    'Why is my fuel economy dropping?',
    'Gas prices are up — what should I change?',
    'What do you know about me that other apps couldn\'t?',
    'Generate a road-safety report for the city',
  ];

  test('rehearse demo chip questions against local Gemma', () async {
    final store = TripStore();
    // In tests rootBundle serves real assets from the project.
    await store.load();
    expect(store.trips.length, greaterThan(100),
        reason: 'trips.json should be loaded');

    final agent = GemmaAgent(store);
    final sw = Stopwatch();
    final failures = <String>[];

    for (final q in questions) {
      final toolsCalled = <String>[];
      sw
        ..reset()
        ..start();
      final answer = await agent.ask(
        const [],
        q,
        onToolCall: toolsCalled.add,
      );
      sw.stop();

      // Surface everything for the transcript.
      // ignore: avoid_print
      print('\n================ Q: $q');
      // ignore: avoid_print
      print('tools called: ${toolsCalled.join(' -> ')}');
      // ignore: avoid_print
      print('elapsed: ${sw.elapsed.inSeconds}s');
      // ignore: avoid_print
      print('A: $answer\n');

      if (answer.isEmpty) failures.add('"$q": empty answer');
      if (answer.contains('Local model error')) {
        failures.add('"$q": Ollama unreachable');
      }
      if (toolsCalled.isEmpty) {
        failures.add('"$q": answered WITHOUT calling any tool');
      }
    }
    expect(failures, isEmpty, reason: failures.join('\n'));
  }, skip: live ? false : 'live rehearsal only (--dart-define=LIVE=true)');
}
