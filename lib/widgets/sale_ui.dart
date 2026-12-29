import 'package:flutter/material.dart';

const _accent = Color(0xff006ac0);
const _line = Color(0xffd6e0ea);
const _ink = Color(0xff192e46);

BoxDecoration salePanel(Color color) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(18),
  border: Border.all(color: const Color(0xffe1e8ef)),
  boxShadow: const [
    BoxShadow(color: Color(0x070e3052), blurRadius: 8, offset: Offset(0, 3)),
  ],
);

InputDecoration saleField(String? label) {
  final outline = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: _line),
  );
  return InputDecoration(
    labelText: label,
    floatingLabelBehavior: FloatingLabelBehavior.always,
    labelStyle: const TextStyle(
      color: Color(0xff435971),
      fontWeight: FontWeight.w600,
    ),
    floatingLabelStyle: WidgetStateTextStyle.resolveWith(
      (states) => TextStyle(
        fontWeight: FontWeight.w600,
        color: states.contains(WidgetState.error)
            ? Colors.red.shade800
            : states.contains(WidgetState.focused)
            ? _accent
            : const Color(0xff435971),
      ),
    ),
    hintStyle: const TextStyle(fontSize: 14, color: Color(0xff718296)),
    prefixIconColor: _accent,
    suffixIconColor: _accent,
    filled: true,
    fillColor: const Color(0xfff8fafd),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    border: outline,
    enabledBorder: outline,
    focusedBorder: outline.copyWith(
      borderSide: const BorderSide(color: _accent, width: 1.8),
    ),
  );
}

class SaleMenu extends StatelessWidget {
  const SaleMenu({
    super.key,
    required this.tooltip,
    required this.onSelected,
    required this.full,
    required this.canConfigure,
    this.extra = const {},
    this.enabled = true,
  });
  final String tooltip;
  final bool? full;
  final bool canConfigure, enabled;
  final Map<String, (IconData, String)> extra;
  final ValueChanged<String> onSelected;

  PopupMenuItem<String> entry(
    String key,
    IconData icon,
    String title, {
    bool? selected,
  }) {
    final active = selected == true;
    return PopupMenuItem<String>(
      value: key,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Semantics(
        selected: selected,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: active ? const Color(0xffe8f4ff) : null,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 21,
                color: active ? _accent : const Color(0xff506681),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    color: active ? _accent : _ink,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (active)
                const Icon(
                  Icons.check_circle_rounded,
                  color: _accent,
                  size: 19,
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: tooltip,
    enabled: enabled,
    onSelected: onSelected,
    icon: const Icon(Icons.more_vert_rounded),
    position: PopupMenuPosition.under,
    constraints: const BoxConstraints.tightFor(width: 250),
    color: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 8,
    shadowColor: const Color(0x44203956),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: _line),
    ),
    itemBuilder: (_) => [
      if (full != null) ...[
        entry(
          'mobile',
          Icons.phone_android_rounded,
          'Mobile POS',
          selected: full == false,
        ),
        entry('full', Icons.receipt_long_outlined, 'Full Sale', selected: full),
        if (canConfigure || extra.isNotEmpty) const PopupMenuDivider(),
      ],
      if (canConfigure)
        entry('charges', Icons.add_card_outlined, 'Additional Charges'),
      for (final e in extra.entries) entry(e.key, e.value.$1, e.value.$2),
    ],
  );
}
