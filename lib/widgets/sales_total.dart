import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class SalesTotal extends StatelessWidget {
  const SalesTotal({super.key, required this.paisa, this.onTap});

  final int? paisa;
  final VoidCallback? onTap;
  static final _money = NumberFormat("'Rs '#,##0.00", 'en_US');

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xff146bb5);
    return Material(
      color: Colors.white,
      elevation: 1,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 18,
                backgroundColor: Color(0xffe5f3ff),
                child: Icon(Icons.receipt_long_outlined, color: blue, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Sales',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xff393c50),
                      ),
                    ),
                    Text(
                      paisa == null
                          ? 'Open Sales to update'
                          : onTap == null
                          ? 'All dates · Cloud'
                          : 'All dates · Last saved',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xff647188),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    paisa == null ? '—' : _money.format(paisa! / 100),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: blue,
                    ),
                  ),
                ),
              ),
              if (onTap != null)
                const Icon(Icons.chevron_right, color: blue, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
