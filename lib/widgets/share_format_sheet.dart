import 'package:flutter/material.dart';

import '../services/invoice_share_service.dart';

Future<InvoiceShareFormat?> pickShareFormat(
  BuildContext context, {
  required String title,
}) => showModalBottomSheet<InvoiceShareFormat>(
  context: context,
  builder: (sheet) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(title, style: Theme.of(sheet).textTheme.titleMedium),
        ),
        ListTile(
          leading: const Icon(Icons.image_outlined),
          title: const Text('Send as image'),
          subtitle: const Text('One PNG per page'),
          onTap: () => Navigator.pop(sheet, InvoiceShareFormat.image),
        ),
        ListTile(
          leading: const Icon(Icons.picture_as_pdf_outlined),
          title: const Text('Send as PDF'),
          subtitle: const Text('All pages in one file'),
          onTap: () => Navigator.pop(sheet, InvoiceShareFormat.pdf),
        ),
      ],
    ),
  ),
);
