import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rsu_ciudadano/core/refresco.dart';

/// Las pantallas se actualizan solas únicamente mientras el ciudadano las está viendo.
void main() {
  testWidgets('refresca solo mientras la pantalla está visible y se detiene al cerrarla', (tester) async {
    var visible = true;
    var veces = 0;
    final refresco = RefrescoVisible(cada: const Duration(seconds: 30), estaVisible: () => visible, refrescar: () async => veces++);

    await tester.pump(const Duration(seconds: 36));
    expect(veces, 1);

    visible = false;
    await tester.pump(const Duration(seconds: 36));
    await tester.pump(const Duration(seconds: 36));
    expect(veces, 1);

    visible = true;
    await tester.pump(const Duration(seconds: 36));
    expect(veces, 2);

    refresco.cerrar();
    await tester.pump(const Duration(minutes: 5));
    expect(veces, 2);
  });

  testWidgets('una pantalla tapada u oculta en otra pestaña no cuenta como visible', (tester) async {
    late BuildContext pestana0;
    Widget app(int indice) => MaterialApp(
          home: IndexedStack(index: indice, children: [
            Builder(builder: (c) {
              pestana0 = c;
              return const SizedBox();
            }),
            const SizedBox(),
          ]),
        );

    await tester.pumpWidget(app(0));
    expect(seEstaViendo(pestana0), isTrue);

    await tester.pumpWidget(app(1));
    expect(seEstaViendo(pestana0), isFalse);

    await tester.pumpWidget(app(0));
    Navigator.of(pestana0).push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();
    expect(seEstaViendo(pestana0), isFalse);
  });
}
