import 'package:flutter/material.dart';

import 'storage/storage.dart';
import 'ui/home.dart';
import 'ui/palette.dart';

class Sweep extends StatelessWidget {
  const Sweep({super.key, required this.storage});
  final Storage storage;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'DevSweep',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: blue,
        primary: blue,
        onSurface: ink,
      ),
      scaffoldBackgroundColor: Colors.white,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 42),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    ),
    home: Home(storage),
  );
}
