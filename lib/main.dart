import 'package:flutter/material.dart';
import 'services/trip_store.dart';
import 'services/tracking_service.dart';
import 'services/gemma_agent.dart';
import 'screens/dashboard_screen.dart';
import 'screens/chat_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CarLinkApp());
}

class CarLinkApp extends StatefulWidget {
  const CarLinkApp({super.key});
  @override
  State<CarLinkApp> createState() => _CarLinkAppState();
}

class _CarLinkAppState extends State<CarLinkApp> {
  final store = TripStore();
  late final tracker = TrackingService(store);
  late final agent = GemmaAgent(store);
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    store.load().then((_) => tracker.start());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CarLink',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF34D399), brightness: Brightness.dark),
        scaffoldBackgroundColor: const Color(0xFF0B1220),
      ),
      home: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          if (!store.loaded) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          return Scaffold(
            body: IndexedStack(
              index: _tab,
              children: [
                DashboardScreen(store: store, tracker: tracker),
                ChatScreen(agent: agent),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
                NavigationDestination(
                    icon: Icon(Icons.auto_awesome), label: 'Ask Gemma'),
              ],
            ),
          );
        },
      ),
    );
  }
}
