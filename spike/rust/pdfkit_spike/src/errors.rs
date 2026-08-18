//! Ultimo erro por thread, exposto ao Dart como string.

use std::cell::RefCell;

thread_local! {
    static LAST_ERROR: RefCell<Option<String>> = const { RefCell::new(None) };
}

pub fn set_last_error(msg: impl Into<String>) {
    let msg = msg.into();
    LAST_ERROR.with(|slot| *slot.borrow_mut() = Some(msg));
}

pub fn take_last_error() -> String {
    LAST_ERROR.with(|slot| slot.borrow_mut().take()).unwrap_or_default()
}

/// Codigos de retorno das funcoes FFI.
/// Valores >= 0 sao sucesso (e podem carregar informacao, como contagem de paginas).
/// ERR_BAD_ARG e ERR_PDFIUM_LOAD ficam reservados para a v1, quando os erros
/// passarem a ser tipados em vez de string.
#[allow(dead_code)]
pub mod code {
    pub const ERR_GENERIC: i32 = -1;
    pub const ERR_BAD_ARG: i32 = -2;
    pub const ERR_PDFIUM_LOAD: i32 = -3;
    pub const ERR_PANIC: i32 = -4;
}
