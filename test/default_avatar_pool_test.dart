import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('内置默认头像池全部资源可正常解码加载', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Wrap(
          children: [
            for (var i = 1; i <= 12; i++)
              Image.asset(
                'lib/assets/default_avatars/avatar_${i.toString().padLeft(2, '0')}.jpg',
                width: 64,
                height: 64,
              ),
          ],
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
