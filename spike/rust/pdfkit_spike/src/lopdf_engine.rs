//! Caminho alternativo, so para a decisao de motor da v1: `lopdf` (Rust puro).
//!
//! NAO participa do spike principal. Existe para responder uma pergunta:
//! se o lopdf der conta do escopo congelado da v1 (mesclar, reordenar, girar,
//! remover, extrair, intercalar, dividir), o projeto fica com **zero** C++ no
//! caminho de escrita e o risco de toolchain cai pela metade.
//!
//! Rode com:  cargo test --features lopdf-engine -- --nocapture
//!
//! Compare com o pdfium em tres eixos: compila sob o NDK? o resultado abre em
//! outros leitores? o arquivo de saida incha?

use std::collections::BTreeMap;

use lopdf::{Document, Object, ObjectId};

/// Mescla A e B com lopdf. Retorna o numero de paginas do resultado.
pub fn merge(path_a: &str, path_b: &str, out_path: &str) -> Result<i32, String> {
    let mut max_id = 1u32;
    let mut documents_pages: BTreeMap<ObjectId, Object> = BTreeMap::new();
    let mut documents_objects: BTreeMap<ObjectId, Object> = BTreeMap::new();
    let mut document = Document::with_version("1.5");

    for path in [path_a, path_b] {
        let mut doc = Document::load(path).map_err(|e| format!("nao abriu '{path}': {e}"))?;
        doc.renumber_objects_with(max_id);
        max_id = doc.max_id + 1;

        for (_, object_id) in doc.get_pages() {
            if let Ok(obj) = doc.get_object(object_id) {
                documents_pages.insert(object_id, obj.to_owned());
            }
        }
        documents_objects.extend(doc.objects.clone());
    }

    let mut catalog: Option<(ObjectId, Object)> = None;
    let mut pages_node: Option<(ObjectId, Object)> = None;

    for (id, object) in &documents_objects {
        // AJUSTE: em versoes recentes `type_name()` devolve Result<&[u8]>;
        // em versoes antigas, Result<&str>. Se nao compilar, troque os b"..."
        // por "..." (ou vice-versa).
        match object.type_name().unwrap_or(b"") {
            b"Catalog" => {
                let id = catalog.as_ref().map(|(i, _)| *i).unwrap_or(*id);
                catalog = Some((id, object.clone()));
            }
            b"Pages" => {
                if let Ok(dict) = object.as_dict() {
                    let mut dict = dict.clone();
                    if let Some((_, prev)) = &pages_node {
                        if let Ok(prev_dict) = prev.as_dict() {
                            dict.extend(prev_dict);
                        }
                    }
                    let id = pages_node.as_ref().map(|(i, _)| *i).unwrap_or(*id);
                    pages_node = Some((id, Object::Dictionary(dict)));
                }
            }
            // Paginas e outlines sao tratadas a parte.
            b"Page" | b"Outlines" | b"Outline" => {}
            _ => {
                document.objects.insert(*id, object.clone());
            }
        }
    }

    let (pages_id, pages_obj) = pages_node.ok_or("nenhum no /Pages encontrado")?;
    let (catalog_id, catalog_obj) = catalog.ok_or("nenhum /Catalog encontrado")?;

    // Reaponta cada pagina para o novo no /Pages.
    for (page_id, page_obj) in &documents_pages {
        if let Ok(dict) = page_obj.as_dict() {
            let mut dict = dict.clone();
            dict.set("Parent", pages_id);
            document.objects.insert(*page_id, Object::Dictionary(dict));
        }
    }

    let kids: Vec<Object> = documents_pages.keys().map(|id| Object::Reference(*id)).collect();
    let count = kids.len() as i32;

    if let Ok(dict) = pages_obj.as_dict() {
        let mut dict = dict.clone();
        dict.set("Count", count as i64);
        dict.set("Kids", kids);
        document.objects.insert(pages_id, Object::Dictionary(dict));
    }

    if let Ok(dict) = catalog_obj.as_dict() {
        let mut dict = dict.clone();
        dict.set("Pages", pages_id);
        dict.remove(b"Outlines");
        document.objects.insert(catalog_id, Object::Dictionary(dict));
    }

    document.trailer.set("Root", catalog_id);
    document.max_id = document.objects.len() as u32;
    document.renumber_objects();
    document.compress();
    document.save(out_path).map_err(|e| format!("nao salvou '{out_path}': {e}"))?;

    Ok(count)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn comparativo_lopdf_vs_pdfium() {
        let base = env!("CARGO_MANIFEST_DIR");
        let corpus = format!("{base}/../../test-corpus");
        let saida = format!("{base}/../../target-spike-out");
        std::fs::create_dir_all(&saida).unwrap();

        let a = format!("{corpus}/frente.pdf");
        let b = format!("{corpus}/verso.pdf");

        let out_lopdf = format!("{saida}/merge_lopdf.pdf");
        let n = merge(&a, &b, &out_lopdf).expect("merge com lopdf falhou");
        let tam_lopdf = std::fs::metadata(&out_lopdf).unwrap().len();

        let out_pdfium = format!("{saida}/merge_pdfium.pdf");
        let n2 = crate::engine::merge(&a, &b, &out_pdfium).expect("merge com pdfium falhou");
        let tam_pdfium = std::fs::metadata(&out_pdfium).unwrap().len();

        println!("lopdf : {n} paginas, {tam_lopdf} bytes");
        println!("pdfium: {n2} paginas, {tam_pdfium} bytes");
        assert_eq!(n, n2, "os dois motores devem produzir o mesmo numero de paginas");
    }
}
