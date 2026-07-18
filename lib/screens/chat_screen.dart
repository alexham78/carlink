import 'package:flutter/material.dart';
import '../services/gemma_agent.dart';

class ChatScreen extends StatefulWidget {
  final GemmaAgent agent;
  const ChatScreen({super.key, required this.agent});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _Msg {
  final String role; // user | assistant | status
  final String text;
  _Msg(this.role, this.text);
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

  Future<void> _send(String text) async {
    if (text.trim().isEmpty || _busy) return;
    setState(() {
      _messages.add(_Msg('user', text));
      _busy = true;
    });
    _controller.clear();
    _autoscroll();

    final answer = await widget.agent.ask(
      _history,
      text,
      onToolCall: (name) {
        setState(() => _messages.add(_Msg('status', 'Gemma → $name()')));
        _autoscroll();
      },
    );

    _history
      ..add({'role': 'user', 'content': text})
      ..add({'role': 'assistant', 'content': answer});

    setState(() {
      _messages.add(_Msg('assistant', answer));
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
    return SafeArea(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            const Icon(Icons.auto_awesome, color: Color(0xFF34D399)),
            const SizedBox(width: 8),
            Text('Ask Gemma',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const Spacer(),
            Text('local · gemma', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
          ]),
        ),
        Expanded(
          child: _messages.isEmpty
              ? _EmptyState(onTap: _send)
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
                width: 60, child: LinearProgressIndicator(minHeight: 2)),
          ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final s in _suggestions)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                      label: Text(s, style: const TextStyle(fontSize: 12)),
                      onPressed: () => _send(s)),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _controller,
                onSubmitted: _send,
                decoration: InputDecoration(
                  hintText: 'Ask about your driving…',
                  filled: true,
                  fillColor: const Color(0xFF111A2E),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
                onPressed: () => _send(_controller.text),
                icon: const Icon(Icons.arrow_upward)),
          ]),
        ),
      ]),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final void Function(String) onTap;
  const _EmptyState({required this.onTap});
  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.lock_outline, size: 40, color: Colors.grey[600]),
          const SizedBox(height: 10),
          Text('Your driving history never leaves this device.\nGemma reasons over it locally.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[500])),
        ]),
      );
}

class _Bubble extends StatelessWidget {
  final _Msg msg;
  const _Bubble({required this.msg});
  @override
  Widget build(BuildContext context) {
    if (msg.role == 'status') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          const Icon(Icons.build_circle_outlined,
              size: 14, color: Color(0xFF34D399)),
          const SizedBox(width: 6),
          Text(msg.text,
              style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF34D399),
                  fontStyle: FontStyle.italic)),
        ]),
      );
    }
    final isUser = msg.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF34D399) : const Color(0xFF111A2E),
          borderRadius: BorderRadius.circular(16),
        ),
        child: SelectableText(msg.text,
            style: TextStyle(
                color: isUser ? const Color(0xFF06281C) : Colors.white,
                fontSize: 14)),
      ),
    );
  }
}
