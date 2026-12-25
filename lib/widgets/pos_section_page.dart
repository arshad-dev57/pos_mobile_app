import 'package:flutter/material.dart';

class PosSectionPage extends StatelessWidget {
  const PosSectionPage({
    super.key,
    required this.title,
    required this.child,
    this.onBack,
    this.actions = const [],
  });
  final String title;
  final Widget child;
  final VoidCallback? onBack;
  final List<Widget> actions;

  static const blue = Color(0xff146bb5);
  static const ink = Color(0xff393c50);
  static const muted = Color(0xff647188);
  static const line = Color(0xffdce6f0);
  static const sky = Color(0xffe5f3ff);
  static const panel = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.all(Radius.circular(10)),
    boxShadow: [
      BoxShadow(color: Color(0x160c4269), offset: Offset(0, 2), blurRadius: 5),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: sky,
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: ink,
      surfaceTintColor: Colors.white,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 0,
      leading: BackButton(onPressed: onBack),
      title: Text(
        title,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      ),
      actionsIconTheme: const IconThemeData(color: blue),
      actions: actions,
    ),
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff89c8ff), sky],
          stops: [0, .14],
        ),
      ),
      child: SafeArea(top: false, child: SizedBox.expand(child: child)),
    ),
  );
}

class PosFilterChip extends StatelessWidget {
  const PosFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    avatar: icon == null
        ? null
        : Icon(
            icon,
            size: 17,
            color: selected ? Colors.white : PosSectionPage.blue,
          ),
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    showCheckmark: false,
    selectedColor: PosSectionPage.blue,
    backgroundColor: const Color(0xffedf6ff),
    side: BorderSide.none,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    labelStyle: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: selected ? Colors.white : PosSectionPage.blue,
    ),
  );
}

class PosEmptyState extends StatelessWidget {
  const PosEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });
  final IconData icon;
  final String title, message;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: Colors.white,
            child: Icon(icon, size: 30, color: PosSectionPage.blue),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: PosSectionPage.ink,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: PosSectionPage.muted),
          ),
        ],
      ),
    ),
  );
}
