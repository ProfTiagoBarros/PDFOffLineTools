//! Superficie C ABI consumida pelo Dart via `dart:ffi`.
//!
//! Deliberadamente minima. O spike NAO usa flutter_rust_bridge: se algo
//! quebrar, a causa tem que ser a toolchain nativa, nao geracao de codigo
//! ou incompatibilidade de versao da ponte. O FRB entra na v1.
//!
//! Regras deste limite:
//!   - nenhum panic atravessa (catch_unwind em toda funcao exportada)
//!   - toda string devolvida ao Dart e liberada com `pdfkit_free_string`
//!   - todo buffer devolvido ao Dart e liberado com `pdfkit_free_buffer`
//!   - retorno < 0 e erro; a mensagem sai por `pdfkit_last_error`

use std::ffi::{c_char, CStr, CString};
use std::panic::{catch_unwind, AssertUnwindSafe};

use crate::engine;
use crate::errors::{code, set_last_error, take_last_error};

/// Miniatura devolvida ao Dart. Layout estavel para leitura via dart:ffi.
#[repr(C)]
pub struct PdfKitThumbnail {
    pub data: *mut u8,
    pub len: i32,
    pub width: i32,
    pub height: i32,
}

fn to_c_string(s: impl Into<Vec<u8>>) -> *mut c_char {
    CString::new(s).unwrap_or_else(|_| CString::new("").unwrap()).into_raw()
}

/// Converte um ponteiro C em &str, registrando erro se for invalido.
unsafe fn as_str<'a>(p: *const c_char, nome: &str) -> Option<&'a str> {
    if p.is_null() {
        set_last_error(format!("argumento '{nome}' e nulo"));
        return None;
    }
    match CStr::from_ptr(p).to_str() {
        Ok(s) => Some(s),
        Err(_) => {
            set_last_error(format!("argumento '{nome}' nao e UTF-8 valido"));
            None
        }
    }
}

/// Executa a operacao capturando panic e convertendo erro em codigo.
fn guard<F: FnOnce() -> Result<i32, String>>(f: F) -> i32 {
    match catch_unwind(AssertUnwindSafe(f)) {
        Ok(Ok(v)) => v,
        Ok(Err(msg)) => {
            set_last_error(msg);
            code::ERR_GENERIC
        }
        Err(_) => {
            set_last_error("panic no nucleo Rust (veja o logcat)");
            code::ERR_PANIC
        }
    }
}

// ---------------------------------------------------------------- diagnostico

#[no_mangle]
pub extern "C" fn pdfkit_version() -> *mut c_char {
    to_c_string(concat!("pdfkit_spike ", env!("CARGO_PKG_VERSION")))
}

/// Confirma que o pdfium carregou. Retorna 1 se sim.
#[no_mangle]
pub extern "C" fn pdfkit_pdfium_ok() -> i32 {
    guard(|| match engine::pdfium() {
        Ok(_) => Ok(1),
        Err(e) => Err(e),
    })
}

/// Mensagem do ultimo erro nesta thread. Consome (chamadas seguintes vem vazias).
/// O chamador libera com `pdfkit_free_string`.
#[no_mangle]
pub extern "C" fn pdfkit_last_error() -> *mut c_char {
    to_c_string(take_last_error())
}

#[no_mangle]
pub extern "C" fn pdfkit_free_string(p: *mut c_char) {
    if p.is_null() {
        return;
    }
    unsafe { drop(CString::from_raw(p)) };
}

#[no_mangle]
pub extern "C" fn pdfkit_free_buffer(data: *mut u8, len: i32) {
    if data.is_null() || len <= 0 {
        return;
    }
    unsafe { drop(Vec::from_raw_parts(data, len as usize, len as usize)) };
}

// ------------------------------------------------------------------ operacoes

/// Numero de paginas, ou codigo negativo em caso de erro.
#[no_mangle]
pub extern "C" fn pdfkit_page_count(path: *const c_char) -> i32 {
    guard(|| {
        let path = unsafe { as_str(path, "path") }.ok_or_else(take_last_error)?;
        engine::page_count(path)
    })
}

/// Renderiza a miniatura em BGRA. Preenche `out`. Retorna 0 em sucesso.
/// O chamador libera `out.data` com `pdfkit_free_buffer`.
#[no_mangle]
pub extern "C" fn pdfkit_render_thumbnail(
    path: *const c_char,
    page_index: i32,
    target_width: i32,
    out: *mut PdfKitThumbnail,
) -> i32 {
    guard(|| {
        if out.is_null() {
            return Err("argumento 'out' e nulo".into());
        }
        let path = unsafe { as_str(path, "path") }.ok_or_else(take_last_error)?;
        let thumb = engine::render_thumbnail(path, page_index, target_width)?;

        let mut bytes = thumb.bytes.into_boxed_slice();
        let len = bytes.len() as i32;
        let data = bytes.as_mut_ptr();
        std::mem::forget(bytes);

        unsafe {
            (*out) = PdfKitThumbnail { data, len, width: thumb.width, height: thumb.height };
        }
        Ok(0)
    })
}

/// Mescla A e B. Retorna o numero de paginas do resultado.
#[no_mangle]
pub extern "C" fn pdfkit_merge(
    path_a: *const c_char,
    path_b: *const c_char,
    out_path: *const c_char,
) -> i32 {
    guard(|| {
        let a = unsafe { as_str(path_a, "path_a") }.ok_or_else(take_last_error)?;
        let b = unsafe { as_str(path_b, "path_b") }.ok_or_else(take_last_error)?;
        let o = unsafe { as_str(out_path, "out_path") }.ok_or_else(take_last_error)?;
        engine::merge(a, b, o)
    })
}

/// Intercala A e B (frente/verso). Retorna o numero de paginas do resultado.
#[no_mangle]
pub extern "C" fn pdfkit_interleave(
    path_a: *const c_char,
    path_b: *const c_char,
    reverse_b: i32,
    out_path: *const c_char,
) -> i32 {
    guard(|| {
        let a = unsafe { as_str(path_a, "path_a") }.ok_or_else(take_last_error)?;
        let b = unsafe { as_str(path_b, "path_b") }.ok_or_else(take_last_error)?;
        let o = unsafe { as_str(out_path, "out_path") }.ok_or_else(take_last_error)?;
        engine::interleave(a, b, reverse_b != 0, o)
    })
}
