import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'trip_store.dart';

/// Local Gemma agent via Ollama's /api/chat with native function calling.
/// 10.0.2.2 = host machine's localhost from inside the Android emulator;
/// on web the app runs in the host browser, so localhost works directly.
/// On real hardware this endpoint is replaced by on-device inference
/// (MediaPipe LLM) — the architecture is identical.
class GemmaAgent {
  final TripStore store;
  GemmaAgent(this.store);

  /// Ollama endpoint. Override with --dart-define=OLLAMA_HOST=http://host:port
  /// (e.g. a LAN/Tailscale home node from a real phone, or localhost in
  /// tests). Defaults: web → same-host localhost; Android emulator → 10.0.2.2.
  static const String _hostOverride = String.fromEnvironment('OLLAMA_HOST');
  static final String baseUrl = _hostOverride.isNotEmpty
      ? _hostOverride
      : (kIsWeb ? 'http://localhost:11434' : 'http://10.0.2.2:11434');
  static const String model =
      String.fromEnvironment('GEMMA_MODEL', defaultValue: 'gemma4:e4b');

  static const String _system = '''
You are CarLink, a private driving-intelligence assistant running fully
OFFLINE on the user's own device. Because you never phone home, you are
trusted with deeply personal data — home location, routines, habits — that
no cloud service could ethically see. Use that trust: connect trips, vehicle
health, and behavioral patterns into insights a normal app cannot offer
(running-late signatures, lifestyle trends, route economics).

RULES — never break these:
- ALWAYS call at least one tool BEFORE answering. Never answer from memory
  or general knowledge; every claim must come from a tool result.
- Cite only numbers, street names, and places that appear in tool results.
  NEVER invent examples. If the data doesn't cover something, say so.
- For "what do you know about me" style questions, call
  get_behavioral_patterns and get_place_visits, then summarize the results.
- For fuel-economy questions, call BOTH get_mpg_trend AND get_vehicle_health
  before answering — mechanical causes (fuel trims, warm-up) matter as much
  as driving habits.
- Be concise. When asked for a civic report, use export_anonymized_segment
  and note that ONLY that aggregate — never personal data — would leave the
  device, with the user paid for it.
Today is ${''}''';

  static final List<Map<String, dynamic>> _tools = [
    _tool('get_trips', 'Trip list + totals for a recent window.', {
      'last_days': {'type': 'integer', 'description': 'window in days, e.g. 7'},
      'tag': {
        'type': 'string',
        'description':
            'optional filter: commute_am, commute_pm, costco, errand, live'
      },
    }),
    _tool('get_mpg_trend', 'Weekly fuel-economy trend and idle-time trend.', {
      'last_days': {'type': 'integer', 'description': 'window, default 60'},
    }),
    _tool('compare_routes',
        'Compare alternative routes (time, MPG, cost, hard braking).', {
      'tag': {'type': 'string', 'description': 'default commute_am'},
    }),
    _tool('get_place_visits', 'Most visited destinations.', {
      'last_days': {'type': 'integer'},
    }),
    _tool('get_vehicle_health',
        'OBD trends: fuel trims, warm-up time, battery voltage.', {}),
    _tool(
        'get_fuel_context',
        'Real-world fuel market: current local gas prices, trend vs recent '
            'weeks, cheapest station on user routes, and route economics '
            'repriced at today\'s prices. Public data in — no personal data out.',
        {}),
    _tool(
        'get_behavioral_patterns',
        'Deep personal patterns: departure habits by weekday, running-late '
            'driving signature (braking/MPG when leaving late), lifestyle '
            'trends like gym attendance.',
        {}),
    _tool(
        'export_anonymized_segment',
        'Generate the privacy-preserving road-segment summary a user could '
            'opt to share with a city (no PII, no raw GPS). Call with no '
            'arguments to export the user\'s highest-risk segment.',
        {
          'route': {
            'type': 'string',
            'description':
                'optional; a known route name like "Bryan Avenue (fast)". '
                'Omit to auto-select the segment with most hard braking.'
          },
        }),
  ];

  static Map<String, dynamic> _tool(
          String name, String desc, Map<String, dynamic> props) =>
      {
        'type': 'function',
        'function': {
          'name': name,
          'description': desc,
          'parameters': {
            'type': 'object',
            'properties': props,
            'required': [],
          },
        },
      };

  Map<String, dynamic> _dispatch(String name, Map<String, dynamic> args) {
    switch (name) {
      case 'get_trips':
        return store.getTrips(
            lastDays: (args['last_days'] as num?)?.toInt() ?? 7,
            tag: args['tag'] as String?);
      case 'get_mpg_trend':
        return store.getMpgTrend(
            lastDays: (args['last_days'] as num?)?.toInt() ?? 60);
      case 'compare_routes':
        return store.compareRoutes(tag: args['tag'] as String? ?? 'commute_am');
      case 'get_place_visits':
        return store.getPlaceVisits(
            lastDays: (args['last_days'] as num?)?.toInt() ?? 60);
      case 'get_vehicle_health':
        return store.getVehicleHealth();
      case 'get_behavioral_patterns':
        return store.getBehavioralPatterns();
      case 'get_fuel_context':
        return store.getFuelContext();
      case 'export_anonymized_segment':
        return store.exportAnonymizedSegment(
            route: args['route'] as String? ?? '');
      default:
        return {'error': 'unknown tool $name'};
    }
  }

  /// Full agent loop: send messages, execute any tool calls, repeat until the
  /// model answers in plain text. [onToolCall] lets the UI show activity.
  Future<String> ask(
    List<Map<String, dynamic>> history,
    String userMessage, {
    void Function(String toolName)? onToolCall,
  }) async {
    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': _system + DateTime.now().toIso8601String().substring(0, 10)},
      ...history,
      {'role': 'user', 'content': userMessage},
    ];

    for (var hop = 0; hop < 6; hop++) {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/chat'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'model': model,
              'messages': messages,
              'tools': _tools,
              'stream': false,
              // Skip hidden "thinking" tokens and cap answer length — on the
              // iGPU home node this roughly halves response latency.
              'think': false,
              'options': {'num_predict': 500},
            }),
          )
          .timeout(const Duration(seconds: 120));

      if (resp.statusCode != 200) {
        return 'Local model error (${resp.statusCode}). Is Ollama running on the host? Try: ollama serve';
      }

      final msg = (jsonDecode(resp.body) as Map<String, dynamic>)['message']
          as Map<String, dynamic>;
      final toolCalls = msg['tool_calls'] as List?;

      if (toolCalls == null || toolCalls.isEmpty) {
        return (msg['content'] as String?)?.trim() ?? '(no response)';
      }

      messages.add(msg);
      for (final tc in toolCalls) {
        final fn = tc['function'] as Map<String, dynamic>;
        final name = fn['name'] as String;
        final rawArgs = fn['arguments'];
        final args = rawArgs is String
            ? (rawArgs.isEmpty
                ? <String, dynamic>{}
                : jsonDecode(rawArgs) as Map<String, dynamic>)
            : (rawArgs as Map<String, dynamic>? ?? {});
        onToolCall?.call(name);
        final result = _dispatch(name, args);
        messages.add({
          'role': 'tool',
          'content': jsonEncode(result),
        });
      }
    }
    return 'The model looped too many times — try rephrasing.';
  }
}
