//! Segundo cliente do nucleo — o teste de fogo do desacoplamento.
//!
//! Roda o mesmo roteiro do app, sem Flutter. Se este binario passa e o app
//! nao, o problema e empacotamento Android, nao logica.
//!
//!   cargo run --bin pdfkit-spike-cli -- ../../test-corpus ../../target-spike-out

use std::process::ExitCode;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().collect();
    let corpus = args.get(1).cloned().unwrap_or_else(|| "test-corpus".to_string());
    let saida = args.get(2).cloned().unwrap_or_else(|| "target-spike-out".to_string());

    println!("pdfKit — spike de viabilidade");
    println!("corpus: {corpus}");
    println!("saida : {saida}\n");

    match pdfkit_spike::roteiro(&corpus, &saida) {
        Ok(log) => {
            for linha in log {
                println!("  {linha}");
            }
            println!("\nSPIKE VERDE — a toolchain fecha neste alvo.");
            ExitCode::SUCCESS
        }
        Err(e) => {
            eprintln!("\nSPIKE VERMELHO: {e}");
            ExitCode::FAILURE
        }
    }
}
