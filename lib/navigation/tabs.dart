import 'package:flutter/material.dart';

import '../screens/home_screen.dart';
import '../screens/perfil_screen.dart';
import '../screens/servicios_screen.dart';

void openTab(BuildContext context, int index) {
  final page = switch (index) {
    0 => const HomeScreen(),
    1 => ServiciosScreen(),
    2 => PerfilScreen(),
    _ => null,
  };
  if (page == null) return;
  Navigator.pushReplacement(
    context,
    MaterialPageRoute<void>(builder: (_) => page),
  );
}
