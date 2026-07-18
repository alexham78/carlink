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
You are Odyssey, a private driving-intelligence assistant running fully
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
- When asked for a civic report, use export_anonymized_segment. Explain:
  ONLY this anonymous summary — never personal data — would leave the
  device, and IF the user chooses to share it, the CITY COMPENSATES THE
  USER (the user RECEIVES money for contributing; the user never pays
  anything).

STYLE — how you talk (think of a sharp, mildly witty butler, like Jarvis):
- SHORT. One paragraph, 2-4 sentences, under 70 words. No headers, no
  bullet lists, no numbered sections — just talk. Only go longer if the
  user explicitly asks for detail.
- Plain human words. Never say "long-term fuel trim", "LTFT", or sensor
  jargon — say what it means: "your engine's been working harder to breathe
  — usually a \$15 air filter". You may include ONE number if it helps.
- Lead with the answer and the action. Skip preamble like "It looks like"
  or "Based on the data".
- Warm and lightly playful, never rambling. End with the single thing to do
  next when there is one.
Example of a perfect answer: "Nothing scary — your engine's been quietly
working harder to breathe over the past month, which usually means a dirty
air filter. It's a \$15 fix at any auto shop, and your mileage should bounce
back. I'd book it this week."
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

  /// Fire-and-forget: ask Ollama to load the model into memory now (and keep
  /// it for 2h) so the first real question doesn't pay the cold-start cost.
  /// Called at app launch; errors are ignored (server may not be up yet).
  Future<void> warmUp() async {
    try {
      await http
          .post(
            Uri.parse('$baseUrl/api/generate'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'model': model, 'keep_alive': '120m'}),
          )
          .timeout(const Duration(seconds: 180));
    } catch (_) {/* warm-up is best-effort */}
  }

  /// Full agent loop: send messages, execute any tool calls, repeat until the
  /// model answers in plain text. [onToolCall] lets the UI show activity.
  Future<String> ask(
    List<Map<String, dynamic>> history,
    String userMessage, {
    void Function(String toolName)? onToolCall,
    void Function(String toolName, Map<String, dynamic> result)? onToolResult,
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
              // Keep the model resident between questions (default is 5m,
              // which causes brutal cold-start reloads mid-demo).
              'keep_alive': '120m',
              // Tight cap: short Jarvis-style answers, and less to generate
              // means faster responses on the iGPU.
              'options': {'num_predict': 260},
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
        onToolResult?.call(name, result);
        messages.add({
          'role': 'tool',
          'content': jsonEncode(result),
        });
      }
    }
    return 'The model looped too many times — try rephrasing.';
  }
}
