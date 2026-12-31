import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/receipt_service.dart';
import '../services/invoice_share_service.dart';
import '../services/sale_print_service.dart';

class SaleDoneSheet extends StatefulWidget {
  const SaleDoneSheet({
    super.key,
    required this.sale,
    required this.pdf,
    required this.onPrint,
    this.readOnly = false,
  });
  final ReceiptSaleData sale;
  final Future<Uint8List> pdf;
  final Future<void> Function() onPrint;
  final bool readOnly;
  @override
  State<SaleDoneSheet> createState() => _SaleDoneSheetState();
}

class _SaleDoneSheetState extends State<SaleDoneSheet> {
  static const blue = Color(0xff0075ce), green = Color(0xff087b51);
  late final preview = SalePrintService.instance.invoicePreview(widget.pdf);
  bool busy = false;
  String? error;
  Future<void> share(bool whatsapp, {bool image = false}) async {
    if (busy) return;
    final box = context.findRenderObject() as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (image) {
        final pages = await preview;
        if (!mounted) return;
        await InvoiceShareService.shareImage(
          pages,
          widget.sale.invoiceNumber,
          origin,
          whatsappPhone: whatsapp ? widget.sale.customerPhone : null,
        );
      } else {
        final bytes = await widget.pdf;
        if (!mounted) return;
        await InvoiceShareService.share(
          bytes,
          widget.sale.invoiceNumber,
          origin,
          whatsappPhone: whatsapp ? widget.sale.customerPhone : null,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not share the file. Your sale is saved.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> shareWhatsApp() async {
    final format = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Text(
                'Send on WhatsApp',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Send as PDF'),
              onTap: () => Navigator.pop(ctx, 'pdf'),
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Send as image'),
              onTap: () => Navigator.pop(ctx, 'image'),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
    if (format != null) await share(true, image: format == 'image');
  }

  @override
  Widget build(BuildContext context) {
    final sale = widget.sale;
    final due = (sale.total - sale.amountPaid).clamp(0.0, double.infinity);
    return DraggableScrollableSheet(
      initialChildSize: .88,
      minChildSize: .45,
      maxChildSize: .97,
      builder: (ctx, scroll) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xffd7dee7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 25,
                          backgroundColor: Color(0xffdff8ed),
                          child: Icon(
                            Icons.check_rounded,
                            size: 32,
                            color: green,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.readOnly ? 'Sale Details' : 'Sale Done',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                sale.invoiceNumber,
                                style: const TextStyle(color: Colors.black54),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xfff0f7ff),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sale.customerName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          if (sale.customerPhone.isNotEmpty)
                            Text(
                              sale.customerPhone,
                              style: const TextStyle(color: Colors.black54),
                            ),
                          const SizedBox(height: 6),
                          Text(
                            'Rs ${sale.total.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: Color(0xff153656),
                            ),
                          ),
                          Text(
                            due > 0
                                ? 'Balance due  Rs ${due.toStringAsFixed(2)}'
                                : 'Paid in full',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: due > 0 ? const Color(0xff9c5300) : green,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: blue,
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                                horizontal: 4,
                              ),
                            ),
                            onPressed: busy ? null : () => share(false),
                            icon: const Icon(Icons.share_outlined, size: 19),
                            label: const Text('Share PDF'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: green,
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                                horizontal: 4,
                              ),
                            ),
                            onPressed: busy ? null : shareWhatsApp,
                            icon: const Icon(Icons.chat_outlined, size: 19),
                            label: const Text('WhatsApp'),
                          ),
                        ),
                      ],
                    ),
                    if (error != null)
                      Text(error!, style: const TextStyle(color: Colors.red)),
                    const SizedBox(height: 18),
                    const Text(
                      'Invoice preview',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    FutureBuilder<List<Uint8List>>(
                      future: preview,
                      builder: (_, snapshot) {
                        if (snapshot.hasError) {
                          return const Text(
                            'Preview unavailable. Use Print to open the PDF.',
                          );
                        }
                        if (!snapshot.hasData) {
                          return const LinearProgressIndicator();
                        }
                        return Column(
                          children: [
                            for (final page in snapshot.data!)
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: const Color(0xffdce4ee),
                                  ),
                                ),
                                child: Image.memory(page, fit: BoxFit.fitWidth),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: busy ? null : widget.onPrint,
                        icon: const Icon(Icons.print_outlined),
                        label: const Text('Print'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: blue),
                        onPressed: () => Navigator.pop(context),
                        child: Text(widget.readOnly ? 'Close' : 'New Sale'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
