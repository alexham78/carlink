import 'package:flutter/material.dart';
import 'services/trip_store.dart';
import 'services/tracking_service.dart';
import 'services/gemma_agent.dart';
import 'theme/app_tokens.dart';
import 'screens/home_screen.dart';
import 'screens/trips_screen.dart';
import 'screens/insights_screen.dart';
import 'screens/you_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OdysseyApp());
}

class OdysseyApp extends StatefulWidget {
  const OdysseyApp({super.key});
  @override
  State<OdysseyApp> createState() => _OdysseyAppState();
}

class _OdysseyAppState extends State<OdysseyApp> {
  final store = TripStore();
  late final tracker = TrackingService(store);
  late final agent = GemmaAgent(store);
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    store.load().then((_) => tracker.start());
    agent.warmUp(); // preload Gemma so the first question isn't a cold start
  }

  void _goTo(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Odyssey',
      debugShowCheckedModeBanner: false,
      theme: AppTokens.theme(),
      // On wide (desktop/web) viewports, present the app at phone width in a
      // rounded frame so layouts don't stretch. Applies to ALL routes.
      builder: (context, child) {
        final w = MediaQuery.sizeOf(context).width;
        if (w <= 500 || child == null) return child ?? const SizedBox();
        return ColoredBox(
          color: const Color(0xFF0C0C0F),
          child: Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                      size: Size(430, MediaQuery.sizeOf(context).height)),
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
      home: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          if (!store.loaded) {
            return const Scaffold(
                body: Center(
                    child: CircularProgressIndicator(color: AppTokens.primary)));
          }
          return Scaffold(
            body: IndexedStack(
              index: _tab,
              children: [
                HomeScreen(
                  store: store,
                  tracker: tracker,
                  agent: agent,
                  onOpenInsights: () => _goTo(2),
                ),
                TripsScreen(store: store),
                InsightsScreen(store: store, agent: agent),
                YouScreen(agent: agent),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _goTo,
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Home'),
                NavigationDestination(
                    icon: Icon(Icons.route_outlined),
                    selectedIcon: Icon(Icons.route_rounded),
                    label: 'Trips'),
                NavigationDestination(
                    icon: Icon(Icons.bolt_outlined),
                    selectedIcon: Icon(Icons.bolt_rounded),
                    label: 'Insights'),
                NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: 'You'),
              ],
            ),
          );
        },
      ),
    );
  }
}
