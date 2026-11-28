import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracking_prd/core/widgets/receipt_uploader.dart';

void main() {
  testWidgets('multiple receipt cards keep attachment actions readable on mobile', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                height: 280,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: List.generate(
                    3,
                    (index) => SizedBox(
                      width: 260,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: ReceiptUploader(
                          imagePath: 'sample_receipt_$index.png',
                          isReadOnly: true,
                          onImageChanged: _ignoreChange,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Receipt Attached'), findsNWidgets(3));
    expect(find.text('View Full'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
}

void _ignoreChange(String? _) {}
