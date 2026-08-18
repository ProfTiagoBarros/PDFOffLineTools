//! pdfKit — spike de viabilidade.
//!
//! Pergunta que este crate existe para responder:
//! **a toolchain nativa (Rust + pdfium sob o NDK) fecha num Android arm64 real?**
//!
//! Tudo aqui e descartavel. Nada deste codigo deve virar a v1 sem passar
//! pela arquitetura de dominio/portas/adaptadores descrita em docs/.

pub mod engine;
pub mod errors;
pub mod ffi;

#[cfg(feature = "lopdf-engine")]
pub mod lopdf_engine;

/// Roteiro do spike executado inteiro em Rust, sem Flutter.
///
/// Usado pelos testes e pelo binario de linha de comando. Se isto passa no
/// host, o Rust esta certo e o que sobrar e problema de empacotamento Android.
pub fn roteiro(dir_corpus: &str, dir_saida: &str) -> Result<Vec<String>, String> {
    let mut log = Vec::new();

    let frente = format!("{dir_corpus}/frente.pdf");
    let verso = format!("{dir_corpus}/verso.pdf");
    let misto = format!("{dir_corpus}/misto.pdf");
    let grande = format!("{dir_corpus}/grande.pdf");

    std::fs::create_dir_all(dir_saida).map_err(|e| format!("nao criou '{dir_saida}': {e}"))?;

    engine::pdfium()?;
    log.push("1. pdfium carregado".to_string());

    let n = engine::page_count(&frente)?;
    if n != 4 {
        return Err(format!("frente.pdf deveria ter 4 paginas, tem {n}"));
    }
    log.push(format!("2. frente.pdf: {n} paginas"));

    let t = engine::render_thumbnail(&misto, 0, 200)?;
    if t.bytes.is_empty() || t.width <= 0 {
        return Err("miniatura veio vazia".into());
    }
    log.push(format!("3. miniatura {}x{} ({} bytes)", t.width, t.height, t.bytes.len()));

    let saida_merge = format!("{dir_saida}/merge.pdf");
    let n = engine::merge(&frente, &verso, &saida_merge)?;
    if n != 8 {
        return Err(format!("merge deveria ter 8 paginas, tem {n}"));
    }
    log.push(format!("4. merge: {n} paginas -> {saida_merge}"));

    // O caso que importa: verso.pdf esta em ordem inversa (V4,V3,V2,V1).
    // Intercalando com reverse_b, a saida tem que ser F1,V1,F2,V2,F3,V3,F4,V4.
    let saida_zip = format!("{dir_saida}/interleave.pdf");
    let n = engine::interleave(&frente, &verso, true, &saida_zip)?;
    if n != 8 {
        return Err(format!("interleave deveria ter 8 paginas, tem {n}"));
    }
    log.push(format!("5. interleave: {n} paginas -> {saida_zip}"));
    log.push("   confira visualmente: F1,V1,F2,V2,F3,V3,F4,V4".to_string());

    // Documento grande: mede o custo de abrir e renderizar longe do inicio.
    let t0 = std::time::Instant::now();
    let n = engine::page_count(&grande)?;
    let t_abrir = t0.elapsed();
    let t0 = std::time::Instant::now();
    let _ = engine::render_thumbnail(&grande, n - 1, 200)?;
    let t_render = t0.elapsed();
    log.push(format!(
        "6. grande.pdf: {n} paginas, abrir {:?}, miniatura da ultima {:?}",
        t_abrir, t_render
    ));

    Ok(log)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn corpus() -> String {
        // rust/pdfkit_spike -> ../../test-corpus
        format!("{}/../../test-corpus", env!("CARGO_MANIFEST_DIR"))
    }

    #[test]
    fn roteiro_completo() {
        let saida = format!("{}/../../target-spike-out", env!("CARGO_MANIFEST_DIR"));
        match roteiro(&corpus(), &saida) {
            Ok(log) => {
                for linha in &log {
                    println!("{linha}");
                }
            }
            Err(e) => panic!("spike falhou: {e}"),
        }
    }
}
