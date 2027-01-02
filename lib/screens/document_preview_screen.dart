import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../services/invoice_share_service.dart';
import '../services/sale_print_service.dart';
import '../widgets/share_format_sheet.dart';

class DocumentPreviewScreen extends StatefulWidget {
  const DocumentPreviewScreen({
    super.key,
    required this.reference,
    required this.partyName,
    this.documentType = 'Sale',
    required this.loadPdf,
    this.title = 'Invoice preview',
    this.shareText,
    this.whatsappPhone,
  });

  final String reference;
  final String partyName;
  final String documentType;
  final String title;
  final Future<Uint8List> Function() loadPdf;

  /// Caption shared alongside the image format (WhatsApp / share sheet).
  final String? shareText;

  /// When set, WhatsApp opens straight into this chat with the file attached.
  final String? whatsappPhone;

  static Future<void> open(
    BuildContext context, {
    required String reference,
    required String partyName,
    String documentType = 'Sale',
    required Future<Uint8List> Function() loadPdf,
    String title = 'Invoice preview',
    String? shareText,
    String? whatsappPhone,
  }) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => DocumentPreviewScreen(
        reference: reference,
        partyName: partyName,
        documentType: documentType,
        title: title,
        loadPdf: loadPdf,
        shareText: shareText,
        whatsappPhone: whatsappPhone,
      ),
    ),
  );

  @override
  State<DocumentPreviewScreen> createState() => _DocumentPreviewScreenState();
}

class _DocumentPreviewScreenState extends State<DocumentPreviewScreen> {
  final transform = TransformationController();
  late Future<List<Uint8List>> pages = renderPages();
  int page = 0;

  Future<List<Uint8List>> renderPages() async {
    final images = await SalePrintService.instance.invoicePreview(
      widget.loadPdf(),
      dpi: 150,
    );
    if (images.isEmpty) throw StateError('No pages to preview');
    return images;
  }

  void selectPage(int index) {
    transform.value = Matrix4.identity();
    setState(() => page = index);
  }

  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffe6edf2),
    appBar: AppBar(
      backgroundColor: const Color(0xff163c50),
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          tooltip: 'Print',
          icon: const Icon(Icons.print_outlined),
          onPressed: () async {
            try {
              final bytes = await widget.loadPdf();
              await Printing.layoutPdf(
                name: InvoiceShareService.partyFilename(
                  widget.partyName,
                  documentType: widget.documentType,
                ),
                onLayout: (_) => bytes,
              );
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not print.')),
                );
              }
            }
          },
        ),
        IconButton(
          tooltip: 'Share',
          icon: const Icon(Icons.share_outlined),
          onPressed: () async {
            try {
              final format = await pickShareFormat(
                context,
                title: 'Share ${widget.title.toLowerCase()}',
              );
              if (!context.mounted || format == null) return;
              final bytes = await widget.loadPdf();
              if (!context.mounted) return;
              final box = context.findRenderObject() as RenderBox?;
              await InvoiceShareService.share(
                bytes,
                widget.reference,
                box == null
                    ? Rect.zero
                    : box.localToGlobal(Offset.zero) & box.size,
                partyName: widget.partyName,
                documentType: widget.documentType,
                format: format,
                whatsappPhone: widget.whatsappPhone,
                text: format == InvoiceShareFormat.image
                    ? widget.shareText
                    : null,
              );
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not share.')),
                );
              }
            }
          },
        ),
      ],
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          Text(
            widget.reference,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: Color(0xffc8e2e5)),
          ),
        ],
      ),
    ),
    body: SafeArea(
      child: FutureBuilder<List<Uint8List>>(
        future: pages,
        builder: (context, result) {
          if (result.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not open the preview.'),
                  TextButton(
                    onPressed: () => setState(() => pages = renderPages()),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          final images = result.data;
          if (images == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return Column(
            children: [
              Expanded(
                child: ClipRect(
                  child: InteractiveViewer(
                    transformationController: transform,
                    maxScale: 5,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Center(
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x330e2636),
                                blurRadius: 9,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Image.memory(
                            images[page],
                            fit: BoxFit.contain,
                            semanticLabel:
                                '${widget.reference}, page ${page + 1}',
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Material(
                color: Colors.white,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (images.length > 1)
                      IconButton(
                        tooltip: 'Previous page',
                        onPressed: page == 0
                            ? null
                            : () => selectPage(page - 1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                    Flexible(
                      child: Text(
                        'Page ${page + 1} of ${images.length}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (images.length > 1)
                      IconButton(
                        tooltip: 'Next page',
                        onPressed: page + 1 == images.length
                            ? null
                            : () => selectPage(page + 1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    const SizedBox(
                      height: 16,
                      child: VerticalDivider(width: 24),
                    ),
                    IconButton(
                      icon: const Icon(Icons.fit_screen),
                      tooltip: 'Fit page',
                      onPressed: () => transform.value = Matrix4.identity(),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
