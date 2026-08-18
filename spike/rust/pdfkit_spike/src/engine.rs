//! Motor do spike: tudo em cima do pdfium.
//!
//! O objetivo aqui NAO e ter uma API bonita — e provar que a toolchain nativa
//! fecha no Android. Quatro operacoes cobrem a duvida inteira:
//!
//!   1. abrir e contar paginas          -> parsing funciona
//!   2. renderizar miniatura            -> render funciona (o mais pesado)
//!   3. mesclar dois documentos         -> escrita funciona
//!   4. intercalar frente/verso         -> o diferencial da v1 e viavel
//!
//! ATENCAO: alguns nomes de metodo do pdfium-render mudaram entre versoes 0.8.x.
//! Os pontos com risco de ajuste estao marcados com `AJUSTE:` e listados em
//! docs/SPIKE.md. Ajustar isso no primeiro build faz parte do spike.

use pdfium_render::prelude::*;

pub struct Thumbnail {
    pub bytes: Vec<u8>,
    pub width: i32,
    pub height: i32,
}

/// Carrega o pdfium.
///
/// No Android o `libpdfium.so` vai dentro do APK (jniLibs/<abi>/) e o linker
/// do sistema o encontra pelo nome. No desktop procuramos ao lado do binario
/// e depois no sistema.
pub fn pdfium() -> Result<Pdfium, String> {
    // Android: dlopen por nome simples.
    if let Ok(b) = Pdfium::bind_to_library("libpdfium.so") {
        return Ok(Pdfium::new(b));
    }
    // Desktop: ao lado do executavel (libpdfium.so / pdfium.dll / libpdfium.dylib).
    if let Ok(b) = Pdfium::bind_to_library(Pdfium::pdfium_platform_library_name_at_path("./")) {
        return Ok(Pdfium::new(b));
    }
    // Ultimo recurso: biblioteca instalada no sistema.
    match Pdfium::bind_to_system_library() {
        Ok(b) => Ok(Pdfium::new(b)),
        Err(e) => Err(format!(
            "nao foi possivel carregar o pdfium ({e}). \
             No Android confira se libpdfium.so esta em jniLibs/<abi>/. \
             No desktop confira se a biblioteca esta ao lado do executavel."
        )),
    }
}

pub fn page_count(path: &str) -> Result<i32, String> {
    let pdfium = pdfium()?;
    let doc = pdfium
        .load_pdf_from_file(path, None)
        .map_err(|e| format!("nao foi possivel abrir '{path}': {e}"))?;
    Ok(doc.pages().len() as i32)
}

pub fn render_thumbnail(path: &str, page_index: i32, target_width: i32) -> Result<Thumbnail, String> {
    if target_width <= 0 {
        return Err("largura alvo precisa ser maior que zero".into());
    }
    let pdfium = pdfium()?;
    let doc = pdfium
        .load_pdf_from_file(path, None)
        .map_err(|e| format!("nao foi possivel abrir '{path}': {e}"))?;

    let pages = doc.pages();
    let total = pages.len() as i32;
    if page_index < 0 || page_index >= total {
        return Err(format!("pagina {page_index} fora do intervalo (0..{})", total - 1));
    }

    let page = pages
        .get(page_index as u16)
        .map_err(|e| format!("nao foi possivel obter a pagina {page_index}: {e}"))?;

    // BGRA casa direto com ui.PixelFormat.bgra8888 do Flutter — sem conversao no Dart.
    let config = PdfRenderConfig::new()
        .set_target_width(target_width)
        .set_maximum_height(target_width * 4)
        .set_format(PdfBitmapFormat::BGRA);

    let bitmap = page
        .render_with_config(&config)
        .map_err(|e| format!("falha ao renderizar a pagina {page_index}: {e}"))?;

    let width = bitmap.width() as i32;
    let height = bitmap.height() as i32;
    // AJUSTE: em algumas versoes este metodo se chama `as_raw_bytes()`,
    // em outras `as_rgba_bytes()` ou `as_bytes()`.
    let bytes = bitmap.as_raw_bytes().to_vec();

    Ok(Thumbnail { bytes, width, height })
}

/// Mescla A e B, nessa ordem, num novo documento.
pub fn merge(path_a: &str, path_b: &str, out_path: &str) -> Result<i32, String> {
    let pdfium = pdfium()?;
    let doc_a = pdfium
        .load_pdf_from_file(path_a, None)
        .map_err(|e| format!("nao foi possivel abrir '{path_a}': {e}"))?;
    let doc_b = pdfium
        .load_pdf_from_file(path_b, None)
        .map_err(|e| format!("nao foi possivel abrir '{path_b}': {e}"))?;

    let mut out = pdfium
        .create_new_pdf()
        .map_err(|e| format!("nao foi possivel criar o documento de saida: {e}"))?;

    // AJUSTE: dependendo da versao pode ser `out.pages()` em vez de `out.pages_mut()`.
    out.pages_mut()
        .append(&doc_a)
        .map_err(|e| format!("falha ao anexar '{path_a}': {e}"))?;
    out.pages_mut()
        .append(&doc_b)
        .map_err(|e| format!("falha ao anexar '{path_b}': {e}"))?;

    let total = out.pages().len() as i32;
    out.save_to_file(out_path)
        .map_err(|e| format!("falha ao salvar '{out_path}': {e}"))?;
    Ok(total)
}

/// Intercala frente e verso — o caso do scanner sem duplex.
///
/// `reverse_b = true` quando o arquivo de versos saiu na ordem inversa,
/// que e o comportamento tipico do alimentador de folhas.
///
/// Esta e a operacao que mais importa provar: e o diferencial da v1 e e a
/// que exige montar um documento pagina a pagina, nao so concatenar.
pub fn interleave(
    path_a: &str,
    path_b: &str,
    reverse_b: bool,
    out_path: &str,
) -> Result<i32, String> {
    let pdfium = pdfium()?;
    let doc_a = pdfium
        .load_pdf_from_file(path_a, None)
        .map_err(|e| format!("nao foi possivel abrir '{path_a}': {e}"))?;
    let doc_b = pdfium
        .load_pdf_from_file(path_b, None)
        .map_err(|e| format!("nao foi possivel abrir '{path_b}': {e}"))?;

    let n_a = doc_a.pages().len() as i32;
    let n_b = doc_b.pages().len() as i32;

    let mut out = pdfium
        .create_new_pdf()
        .map_err(|e| format!("nao foi possivel criar o documento de saida: {e}"))?;

    let mut dest: u16 = 0;
    let max = n_a.max(n_b);
    for i in 0..max {
        if i < n_a {
            // AJUSTE: assinatura de `copy_page_from_document` varia entre versoes.
            out.pages_mut()
                .copy_page_from_document(&doc_a, i as u16, dest)
                .map_err(|e| format!("falha ao copiar a pagina {i} de A: {e}"))?;
            dest += 1;
        }
        if i < n_b {
            let src_index = if reverse_b { n_b - 1 - i } else { i };
            out.pages_mut()
                .copy_page_from_document(&doc_b, src_index as u16, dest)
                .map_err(|e| format!("falha ao copiar a pagina {src_index} de B: {e}"))?;
            dest += 1;
        }
    }

    let total = out.pages().len() as i32;
    out.save_to_file(out_path)
        .map_err(|e| format!("falha ao salvar '{out_path}': {e}"))?;
    Ok(total)
}
