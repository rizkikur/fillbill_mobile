import 'package:fillbill_mobile/features/products/presentation/contact_phone_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('fillbill/contact_picker');
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  testWidgets('returns the selected Indonesian number in local format', (
    tester,
  ) async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'pickPhoneNumber');
      return '+62 (812) 3456-7890';
    });
    final selections = <String>[];
    await _openPicker(tester, selections);
    expect(selections, ['081234567890']);
  });

  testWidgets('leaves the destination alone on cancellation', (tester) async {
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    final selections = <String>[];
    await _openPicker(tester, selections);
    expect(selections, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('rejects a number outside the expected mobile format', (
    tester,
  ) async {
    messenger.setMockMethodCallHandler(channel, (_) async => '+65 8123 4567');
    final selections = <String>[];
    await _openPicker(tester, selections);
    expect(selections, isEmpty);
    expect(
      find.text('Pilih kontak dengan nomor ponsel Indonesia yang valid.'),
      findsOneWidget,
    );
  });
}

Future<void> _openPicker(WidgetTester tester, List<String> selections) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: ContactPhoneButton(onPhoneSelected: selections.add)),
    ),
  );
  await tester.tap(find.byTooltip('Pilih dari Buku Kontak'));
  await tester.pumpAndSettle();
}
