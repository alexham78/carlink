import 'package:flutter/material.dart';
import '../services/gemma_agent.dart';
import '../screens/chat_screen.dart';

/// Maps a trip destination to a representative rounded Material icon.
IconData destinationIcon(String destination) {
  switch (destination) {
    case 'Costco Tustin':
      return Icons.shopping_cart_rounded;
    case 'Office':
      return Icons.work_rounded;
    case 'Gym':
      return Icons.fitness_center_rounded;
    case 'Kura Sushi':
      return Icons.restaurant_rounded;
    case 'Target Irvine':
    case "Trader Joe's":
      return Icons.storefront_rounded;
    case 'Home':
      return Icons.home_rounded;
    default:
      return Icons.directions_car_rounded;
  }
}

/// Pushes the chat as a full-screen route, optionally auto-sending a question.
void openChat(BuildContext context, GemmaAgent agent, {String? question}) {
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => ChatScreen(agent: agent, initialQuestion: question),
  ));
}
