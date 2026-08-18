// pdfKit — spike de viabilidade.
//
// Uma tela, um botão. O botão roda o roteiro inteiro e diz VERDE ou VERMELHO.
// Não há UX aqui de propósito: a pergunta deste app é se a toolchain nativa
// fecha no Android, não se a interface é boa.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import 'pdfkit_ffi.dart';

void main() => runApp(const SpikeApp());

class SpikeApp extends StatelessWidget {
  const SpikeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'pdfKit — spike',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3B5BDB)),
          useMaterial3: true,
        ),
        home: const SpikePage(),
      );
}

enum Resultado { naoRodou, verde, vermelho }

class SpikePage extends StatefulWidget {
  const SpikePage({super.key});
  @override
  State<SpikePage> createState() => _SpikePageState();
}

class _SpikePageState extends State<SpikePage> {
  final List<String> _log = [];
  Resultado _resultado = Resultado.naoRodou;
  bool _rodando = false;
  ui.Image? _miniatura;

  static const _corpus = ['frente.pdf', 'verso.pdf', 'misto.pdf', 'grande.pdf'];

  void _linha(String s) {
    setState(() => _log.add(s));
  }

  /// O Rust precisa de caminhos reais no sistema de arquivos; assets do Flutter
  /// vivem dentro do APK. Copiamos uma vez para o diretório do app.
  Future<String> _prepararCorpus() async {
    final dir = await getApplicationDocumentsDirectory();
    final destino = Directory('${dir.path}/corpus');
    if (!destino.existsSync()) destino.createSync(recursive: true);
    for (final nome in _corpus) {
      final arquivo = File('${destino.path}/$nome');
      if (!arquivo.existsSync()) {
        final dados = await rootBundle.load('assets/corpus/$nome');
        await arquivo.writeAsBytes(dados.buffer.asUint8List(), flush: true);
      }
    }
    return destino.path;
  }

  Future<void> _mostrar(Thumbnail t) async {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      t.bgra,
      t.width,
      t.height,
      ui.PixelFormat.bgra8888,
      completer.complete,
    );
    final img = await completer.future;
    setState(() => _miniatura = img);
  }

  Future<void> _rodar() async {
    setState(() {
      _log.clear();
      _resultado = Resultado.naoRodou;
      _miniatura = null;
      _rodando = true;
    });

    final relogio = Stopwatch()..start();
    int marca() {
      final ms = relogio.elapsedMilliseconds;
      relogio.reset();
      return ms;
    }

    try {
      final pdfkit = PdfKit.instance;
      _linha('núcleo: ${pdfkit.version()}');

      // 1. A biblioteca nativa carregou?
      if (!pdfkit.pdfiumOk()) throw Exception('pdfium não carregou');
      _linha('1. pdfium carregado  (${marca()} ms)');

      final dir = await _prepararCorpus();
      final saida = (await getApplicationDocumentsDirectory()).path;
      marca();

      // 2. Parsing.
      final n = pdfkit.pageCount('$dir/frente.pdf');
      if (n != 4) throw Exception('frente.pdf deveria ter 4 páginas, tem $n');
      _linha('2. frente.pdf: $n páginas  (${marca()} ms)');

      // 3. Render — a operação mais pesada.
      final t = pdfkit.renderThumbnail('$dir/misto.pdf', 0, 320);
      await _mostrar(t);
      _linha('3. miniatura ${t.width}x${t.height}, ${t.bgra.length} bytes  (${marca()} ms)');

      // 4. Escrita.
      final nm = pdfkit.merge('$dir/frente.pdf', '$dir/verso.pdf', '$saida/merge.pdf');
      if (nm != 8) throw Exception('merge deveria ter 8 páginas, tem $nm');
      _linha('4. merge: $nm páginas  (${marca()} ms)');

      // 5. O diferencial da v1: intercalar frente/verso com o verso invertido.
      final ni = pdfkit.interleave(
        '$dir/frente.pdf',
        '$dir/verso.pdf',
        reverseB: true,
        out: '$saida/interleave.pdf',
      );
      if (ni != 8) throw Exception('interleave deveria ter 8 páginas, tem $ni');
      _linha('5. interleave: $ni páginas  (${marca()} ms)');
      _linha('   esperado ao abrir: F1,V1,F2,V2,F3,V3,F4,V4');

      // 6. Documento grande — custo real no aparelho.
      final ng = pdfkit.pageCount('$dir/grande.pdf');
      _linha('6. grande.pdf: $ng páginas abertas em ${marca()} ms');
      pdfkit.renderThumbnail('$dir/grande.pdf', ng - 1, 320);
      _linha('   miniatura da última página: ${marca()} ms');

      _linha('');
      _linha('arquivos gerados em: $saida');
      setState(() => _resultado = Resultado.verde);
    } catch (e) {
      _linha('');
      _linha('FALHA: $e');
      setState(() => _resultado = Resultado.vermelho);
    } finally {
      setState(() => _rodando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cor = switch (_resultado) {
      Resultado.verde => Colors.green.shade700,
      Resultado.vermelho => Colors.red.shade700,
      Resultado.naoRodou => Theme.of(context).colorScheme.outline,
    };
    final rotulo = switch (_resultado) {
      Resultado.verde => 'SPIKE VERDE — a toolchain fecha neste aparelho',
      Resultado.vermelho => 'SPIKE VERMELHO — veja a falha abaixo',
      Resultado.naoRodou => 'ainda não rodou',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('pdfKit — spike de viabilidade')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              onPressed: _rodando ? null : _rodar,
              icon: _rodando
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.play_arrow),
              label: Text(_rodando ? 'rodando…' : 'Rodar o spike'),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                border: Border.all(color: cor, width: 2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(rotulo,
                  style: TextStyle(color: cor, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 12),
            if (_miniatura != null)
              SizedBox(
                height: 180,
                child: RawImage(image: _miniatura, fit: BoxFit.contain),
              ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: SingleChildScrollView(
                  child: SelectableText(
                    _log.isEmpty ? 'toque em "Rodar o spike"' : _log.join('\n'),
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
