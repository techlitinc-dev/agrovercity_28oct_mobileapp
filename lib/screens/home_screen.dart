import 'package:flutter/material.dart';
import '../models/user_model.dart';
import 'farmer_landing_screen.dart';

/// Main Entry Dashboard Screen.
/// Seamlessly presents the High-Fidelity Farmer Persona Landing Page.
class HomeScreen extends StatelessWidget {
  final UserModel user;

  const HomeScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return FarmerLandingScreen(user: user);
  }
}
