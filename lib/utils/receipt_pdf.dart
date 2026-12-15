import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/order.dart';
import '../theme/app_theme.dart';

/// Builds a printable/shareable PDF receipt for [order] and opens the
/// platform share/print sheet. Amounts come from the server-stored order.
Future<void> shareReceiptPdf(ShopOrder order) async {
  final doc = pw.Document();
  String money(double v) => '\$${v.toStringAsFixed(2)}';
  final date = order.createdAt;
  final dateText = date == null
      ? ''
      : '${date.day}/${date.month}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('M2 Shop',
                  style: pw.TextStyle(fontSize: 28, fontWeight: pw.FontWeight.bold)),
              pw.Text('RECEIPT', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Text('Shop Smart. Live Better.',
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
          pw.SizedBox(height: 16),
          pw.Text('Order #${order.id}'),
          if (dateText.isNotEmpty) pw.Text('Date: $dateText'),
          pw.Text('Status: ${order.status}'),
          pw.Text('Payment: ${order.paymentMethod} (${order.paymentStatus})'),
          if (order.trackingNumber != null)
            pw.Text('Tracking: ${order.trackingNumber}'),
          pw.SizedBox(height: 12),
          pw.Text('Delivery address',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.Text(order.shippingAddress.summary),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: ['Item', 'Qty', 'Price', 'Total'],
            data: [
              for (final item in order.items)
                [
                  item.variantLabel.isEmpty ? item.name : '${item.name} (${item.variantLabel})',
                  '${item.quantity}',
                  money(item.priceAtPurchase),
                  money(item.lineTotal),
                ],
            ],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 11),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            cellAlignments: {
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
            },
          ),
          pw.SizedBox(height: 12),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('Subtotal: ${money(order.subtotal)}'),
                if (order.discountAmount > 0)
                  pw.Text('Coupon discount: -${money(order.discountAmount)}'),
                if (order.loyaltyDiscount > 0)
                  pw.Text(
                      'Loyalty (${order.loyaltyPointsRedeemed} pts): -${money(order.loyaltyDiscount)}'),
                pw.Text('Delivery: ${order.deliveryFee == 0 ? 'FREE' : money(order.deliveryFee)}'),
                pw.SizedBox(height: 6),
                pw.Text('TOTAL: ${money(order.total)}',
                    style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
              ],
            ),
          ),
          pw.Spacer(),
          pw.Center(
            child: pw.Text('Thank you for shopping with M2 Shop',
                style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
          ),
        ],
      ),
    ),
  );

  final bytes = await doc.save();
  await Printing.sharePdf(
      bytes: Uint8List.fromList(bytes), filename: 'm2-receipt-${order.id}.pdf');
}

/// Purple shade used for accents in case a caller needs it.
const receiptAccent = AppColors.primary;
