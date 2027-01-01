import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class PartyListTile extends StatelessWidget {
  const PartyListTile({
    super.key,
    required this.name,
    required this.subtitle,
    required this.receivable,
    required this.selecting,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    required this.detailsLabel,
    this.onDetails,
  });

  final String name, subtitle, detailsLabel;
  // Positive means money owed to us for both types of party.
  final double? receivable;
  final bool selecting, selected;
  final VoidCallback onTap, onLongPress;
  final VoidCallback? onDetails;
  static final _whole = NumberFormat('#,##0', 'en_US');
  static final _decimal = NumberFormat('#,##0.00', 'en_US');

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xff393c50);
    final amount = receivable?.abs();
    final owesUs = (receivable ?? 0) > .009;
    final weOwe = (receivable ?? 0) < -.009;
    final color = owesUs
        ? const Color(0xff08ae81)
        : weOwe
        ? const Color(0xffe34b52)
        : ink;
    return Material(
      color: selected ? const Color(0xffe1f2ff) : Colors.white,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 17),
          child: LayoutBuilder(
            builder: (_, constraints) => Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xff797f95),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (selecting)
                  Icon(selected ? Icons.check_circle : Icons.circle_outlined)
                else if (onDetails != null)
                  IconButton(
                    tooltip: detailsLabel,
                    onPressed: onDetails,
                    icon: const Icon(Icons.info_outline),
                  ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * .4,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        amount == null
                            ? 'Balance unavailable'
                            : 'PKR ${(amount % 1 == 0 ? _whole : _decimal).format(amount)}',
                        maxLines: 2,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: color,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (owesUs || weOwe)
                        Text(
                          owesUs ? "You'll Get" : "You'll Pay",
                          style: TextStyle(color: color, fontSize: 13),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
