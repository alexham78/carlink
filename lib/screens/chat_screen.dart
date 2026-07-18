import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../services/gemma_agent.dart';
import '../theme/app_tokens.dart';
import '../widgets/ai_gradient.dart';

class ChatScreen extends StatefulWidget {
  final GemmaAgent agent;

  /// If provided, this question is auto-sent when the screen opens — used by the
  /// "Why?" / "Ask Gemma why" entry points across the app.
  final String? initialQuestion;
  const ChatScreen({super.key, required this.agent, this.initialQuestion});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _Msg {
  final String role; // user | assistant | status
  final String text;

  /// Tool results gathered while answering — used to render charts inline.
  final Map<String, Map<String, dynamic>> toolData;
  _Msg(this.role, this.text, {this.toolData = const {}});
}

class _ChatScreenState extends State<ChatScreen> {
  final _messages = <_Msg>[];
  final _history = <Map<String, dynamic>>[]; // model-facing history
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false;

  static const _suggestions = [
    'What do you know about me that other apps couldn\'t?',
    'Gas prices are up — what should I change?',
    'Why is my fuel economy dropping?',
    "What's my cheapest route to work?",
    'What are my regular weekly spots?',
    'How much time did I spend driving this week?',
    'Generate a road-safety report for the city',
    'Tell me about the trip I just recorded',
  ];

  @override
  void initState() {
    super.initState();
    final q = widget.initialQuestion;
    if (q != null && q.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _send(q));
    }
  }

  /// Human-readable activity lines — what Gemma is doing, not the API call.
  static String _friendlyToolLabel(String tool) => switch (tool) {
        'get_trips' => 'Looking through your recent trips…',
        'get_mpg_trend' => 'Checking your fuel-economy trend…',
        'compare_routes' => 'Comparing your routes…',
        'get_place_visits' => 'Reviewing the places you go…',
        'get_vehicle_health' => 'Reading your engine\'s vitals…',
        'get_behavioral_patterns' => 'Studying your driving patterns…',
        'get_fuel_context' => 'Checking local gas prices…',
        'export_anonymized_segment' => 'Building your anonymized road report…',
        _ => 'Working on it…',
      };

  Future<void> _send(String text) async {
    if (text.trim().isEmpty || _busy) return;
    setState(() {
      _messages.add(_Msg('user', text));
      _busy = true;
    });
    _controller.clear();
    _autoscroll();

    final toolData = <String, Map<String, dynamic>>{};
    final answer = await widget.agent.ask(
      _history,
      text,
      onToolCall: (name) {
        setState(() => _messages.add(_Msg('status', _friendlyToolLabel(name))));
        _autoscroll();
      },
      onToolResult: (name, result) => toolData[name] = result,
    );

    _history
      ..add({'role': 'user', 'content': text})
      ..add({'role': 'assistant', 'content': answer});

    setState(() {
      _messages.add(_Msg('assistant', answer, toolData: toolData));
      _busy = false;
    });
    _autoscroll();
  }

  void _autoscroll() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _scroll.animateTo(
          _scroll.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTokens.surface,
      appBar: AppBar(
        backgroundColor: AppTokens.surface,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Row(children: [
          const GradientIcon(Icons.auto_awesome_rounded, size: 22),
          const SizedBox(width: 8),
          Text('Ask Gemma',
              style: AppTokens.sora(size: 18, weight: FontWeight.w700)),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(children: [
              const Icon(Icons.lock_rounded,
                  size: 13, color: AppTokens.primary),
              const SizedBox(width: 4),
              Text('local · gemma',
                  style: AppTokens.manrope(
                      size: 12, color: AppTokens.onSurfaceVariant)),
            ]),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: _messages.isEmpty
                ? const _EmptyState()
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, i) => _Bubble(msg: _messages[i]),
                  ),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: SizedBox(
                  width: 80,
                  child: LinearProgressIndicator(
                      minHeight: 2, color: AppTokens.primary)),
            ),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final s in _suggestions)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(s),
                      labelStyle: AppTokens.manrope(
                          size: 12,
                          weight: FontWeight.w600,
                          color: AppTokens.onSurface),
                      backgroundColor: AppTokens.surfaceContainer,
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppTokens.rChip)),
                      onPressed: () => _send(s),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  onSubmitted: _send,
                  style: AppTokens.manrope(size: 14),
                  decoration: InputDecoration(
                    hintText: 'Ask about your driving…',
                    hintStyle: AppTokens.manrope(
                        size: 14, color: AppTokens.onSurfaceVariant),
                    filled: true,
                    fillColor: AppTokens.surfaceContainer,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26),
                        borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                    color: AppTokens.primary, shape: BoxShape.circle),
                child: IconButton(
                  onPressed: () => _send(_controller.text),
                  icon: const Icon(Icons.arrow_upward_rounded,
                      color: AppTokens.onPrimary),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.lock_outline_rounded,
                size: 42, color: AppTokens.outline),
            const SizedBox(height: 12),
            Text(
                'Your driving history never leaves this device.\nGemma reasons over it locally.',
                textAlign: TextAlign.center,
                style: AppTokens.manrope(
                    size: 14, color: AppTokens.onSurfaceVariant, height: 1.5)),
          ]),
        ),
      );
}

class _Bubble extends StatelessWidget {
  final _Msg msg;
  const _Bubble({required this.msg});
  @override
  Widget build(BuildContext context) {
    if (msg.role == 'status') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          const Icon(Icons.build_circle_outlined,
              size: 14, color: AppTokens.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(msg.text,
                style: AppTokens.manrope(
                        size: 12, color: AppTokens.primary)
                    .copyWith(fontStyle: FontStyle.italic)),
          ),
        ]),
      );
    }
    final isUser = msg.role == 'user';
    final base = AppTokens.manrope(
        size: 14,
        height: 1.45,
        color: isUser ? AppTokens.onPrimary : AppTokens.onSurface);
    final charts = isUser ? const <Widget>[] : _chartsFor(msg.toolData);
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color:
              isUser ? AppTokens.primary : AppTokens.surfaceContainer,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isUser ? 20 : 6),
            bottomRight: Radius.circular(isUser ? 6 : 20),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText.rich(
                TextSpan(children: _richify(msg.text, base, isUser)),
                style: base),
            ...charts,
          ],
        ),
      ),
    );
  }

  /// Markdown-lite: **bold** → bold (primary-tinted in assistant bubbles),
  /// *italic* → italic, `code` → monospace chip. Headers/bullets are left as
  /// plain text (the prompt discourages them anyway).
  static List<TextSpan> _richify(String text, TextStyle base, bool isUser) {
    final spans = <TextSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*|`(.+?)`', dotAll: true);
    var i = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > i) spans.add(TextSpan(text: text.substring(i, m.start)));
      if (m.group(1) != null) {
        spans.add(TextSpan(
            text: m.group(1),
            style: base.copyWith(
                fontWeight: FontWeight.w800,
                color: isUser ? AppTokens.onPrimary : AppTokens.primary)));
      } else if (m.group(2) != null) {
        spans.add(TextSpan(
            text: m.group(2),
            style: base.copyWith(fontStyle: FontStyle.italic)));
      } else {
        spans.add(TextSpan(
            text: m.group(3),
            style: base.copyWith(
                fontFamily: 'monospace',
                backgroundColor: isUser
                    ? Colors.white.withValues(alpha: .18)
                    : AppTokens.surfaceContainerHigh)));
      }
      i = m.end;
    }
    if (i < text.length) spans.add(TextSpan(text: text.substring(i)));
    return spans;
  }

  /// Small inline visualizations for the data Gemma just looked at.
  static List<Widget> _chartsFor(Map<String, Map<String, dynamic>> data) {
    final out = <Widget>[];
    final mpg = data['get_mpg_trend'];
    if (mpg != null && (mpg['weekly'] as List?)?.isNotEmpty == true) {
      out.add(_MpgSparkline(weekly: (mpg['weekly'] as List)));
    }
    final routes = data['compare_routes'];
    if (routes != null && (routes['routes'] as List?)?.isNotEmpty == true) {
      out.add(_RouteBars(routes: (routes['routes'] as List)));
    }
    final visits = data['get_place_visits'];
    if (visits != null && (visits['visits'] as List?)?.isNotEmpty == true) {
      out.add(_VisitBars(visits: (visits['visits'] as List)));
    }
    final fuel = data['get_fuel_context'];
    if (fuel != null) out.add(_FuelChips(fuel: fuel));
    return out;
  }
}

/// Weekly MPG line — the trend Gemma described, drawn from the same numbers.
class _MpgSparkline extends StatelessWidget {
  final List weekly;
  const _MpgSparkline({required this.weekly});
  @override
  Widget build(BuildContext context) {
    final spots = [
      for (var i = 0; i < weekly.length; i++)
        FlSpot(i.toDouble(), (weekly[i]['avg_mpg'] as num).toDouble())
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        height: 90,
        child: LineChart(LineChartData(
          gridData: const FlGridData(show: false),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          lineTouchData: const LineTouchData(enabled: false),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: AppTokens.primary,
              barWidth: 3,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                  show: true,
                  color: AppTokens.primary.withValues(alpha: .12)),
            ),
          ],
        )),
      ),
    );
  }
}

/// Route comparison: fuel cost per trip as horizontal bars.
class _RouteBars extends StatelessWidget {
  final List routes;
  const _RouteBars({required this.routes});
  @override
  Widget build(BuildContext context) {
    final maxFuel = routes
        .map((r) => (r['avg_fuel_usd'] as num).toDouble())
        .reduce((a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final r in routes) ...[
            Text('${r['route']} · ${r['avg_min']} min',
                style: AppTokens.manrope(
                    size: 11, color: AppTokens.onSurfaceVariant)),
            const SizedBox(height: 3),
            Row(children: [
              Expanded(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor:
                      ((r['avg_fuel_usd'] as num).toDouble() / maxFuel)
                          .clamp(0.05, 1.0),
                  child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                          color: AppTokens.primary,
                          borderRadius: BorderRadius.circular(5))),
                ),
              ),
              const SizedBox(width: 8),
              Text('\$${r['avg_fuel_usd']}',
                  style: AppTokens.manrope(
                      size: 11,
                      weight: FontWeight.w700,
                      color: AppTokens.onSurface)),
            ]),
            const SizedBox(height: 7),
          ],
        ],
      ),
    );
  }
}

/// Most-visited places as compact bars.
class _VisitBars extends StatelessWidget {
  final List visits;
  const _VisitBars({required this.visits});
  @override
  Widget build(BuildContext context) {
    final top = visits.take(4).toList();
    final maxCount =
        top.map((v) => (v['count'] as num).toDouble()).reduce((a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        children: [
          for (final v in top)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(children: [
                SizedBox(
                    width: 92,
                    child: Text('${v['place']}',
                        overflow: TextOverflow.ellipsis,
                        style: AppTokens.manrope(
                            size: 11, color: AppTokens.onSurfaceVariant))),
                Expanded(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: ((v['count'] as num).toDouble() / maxCount)
                        .clamp(0.08, 1.0),
                    child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                            color: AppTokens.secondaryContainer,
                            borderRadius: BorderRadius.circular(5))),
                  ),
                ),
                const SizedBox(width: 6),
                Text('${v['count']}',
                    style: AppTokens.manrope(
                        size: 11,
                        weight: FontWeight.w700,
                        color: AppTokens.onSurface)),
              ]),
            ),
        ],
      ),
    );
  }
}

/// Gas price then→now chips plus the monthly-savings highlight.
class _FuelChips extends StatelessWidget {
  final Map<String, dynamic> fuel;
  const _FuelChips({required this.fuel});
  @override
  Widget build(BuildContext context) {
    final now = fuel['local_avg_price_usd_gal'];
    final was = fuel['six_weeks_ago'];
    final econ = fuel['route_economics_at_current_price'] as Map<String, dynamic>?;
    final savings = econ?['monthly_savings_if_switching'];
    Widget chip(String label, String value, {Color? color}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
              color: AppTokens.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text(value,
                style: AppTokens.sora(
                    size: 14,
                    weight: FontWeight.w700,
                    color: color ?? AppTokens.onSurface)),
            Text(label,
                style: AppTokens.manrope(
                    size: 10, color: AppTokens.onSurfaceVariant)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        chip('6 wks ago', '\$$was'),
        chip('today', '\$$now', color: AppTokens.warn),
        if (savings != null && (savings as num) > 0)
          chip('save/mo', '\$$savings', color: AppTokens.positive),
      ]),
    );
  }
}
