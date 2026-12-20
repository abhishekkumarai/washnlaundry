import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/models.dart';

class InvoicePdf {
  static Future<void> shareOrderInvoice(CustomerOrder order, {required String shopName}) async {
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(shopName.isNotEmpty ? shopName : 'WashNLaundry',
                style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            pw.Text('Invoice / Order Receipt', style: const pw.TextStyle(fontSize: 13)),
            pw.Divider(),
            pw.SizedBox(height: 8),
            pw.Text('Order #: ${order.orderNumber}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.Text('Status: ${order.displayStatus}'),
            pw.Text('Payment: ${order.paymentStatus}'),
            if (order.scheduledDate != null && order.scheduledDate!.isNotEmpty)
              pw.Text('Scheduled Date: ${order.scheduledDate}'),
            if (order.address != null && order.address!.isNotEmpty)
              pw.Text('Address: ${order.address}'),
            pw.SizedBox(height: 16),
            pw.TableHelper.fromTextArray(
              headers: ['Item', 'Service', 'Qty', 'Rate', 'Total'],
              data: [
                for (final item in order.items)
                  [
                    item.title,
                    item.serviceType,
                    '${item.quantity}',
                    'Rs. ${item.unitPrice.toStringAsFixed(2)}',
                    'Rs. ${item.totalPrice.toStringAsFixed(2)}',
                  ],
              ],
            ),
            pw.SizedBox(height: 16),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Total: Rs. ${order.totalAmount.toStringAsFixed(2)}',
                      style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Paid: Rs. ${order.paidAmount.toStringAsFixed(2)}'),
                  pw.Text('Due: Rs. ${order.dueAmount.toStringAsFixed(2)}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final bytes = await doc.save();
    await Printing.sharePdf(bytes: bytes, filename: 'invoice-${order.orderNumber}.pdf');
  }
}
