import 'package:material_ui/material_ui.dart';
import 'package:flutter_cached_pdfview/flutter_cached_pdfview.dart';

class ViewOrderInvoiceScreen extends StatelessWidget {
  const ViewOrderInvoiceScreen({
    super.key,
    this.filePath,
  });

  final String? filePath;

  @override
  Widget build(BuildContext context) {
    final path = filePath?.trim() ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text("Invoice"),
      ),
      body: SafeArea(
          top: false,
          child: path.isEmpty
              ? const Center(child: Text('Invoice file is unavailable'))
              : const PDF(
                  enableSwipe: true,
                  swipeHorizontal: true,
                  autoSpacing: false,
                  pageFling: false,
                ).fromPath(path)),
    );
  }
}
