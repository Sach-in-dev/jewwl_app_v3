import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jewwl_app/widgets/brand_logo.dart';

void main() {
  testWidgets('VarsoLogo renders the website logo asset', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: VarsoLogo(width: 240)),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<AssetImage>());
    expect((image.image as AssetImage).assetName, 'assets/images/varso_logo.png');
    expect(find.bySemanticsLabel('Varso - The Heritage Jewellery'), findsOneWidget);
  });
}
