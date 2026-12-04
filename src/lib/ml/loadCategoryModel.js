let cachedModel = null;
let inflightPromise = null;

/**
 * Lazy-load model kategori dari /ml/manifest.json -> file model berversi.
 * Gagal secara diam (return null) agar form pengeluaran tetap berjalan normal.
 */
export async function loadCategoryModel() {
  if (cachedModel) return cachedModel;
  if (inflightPromise) return inflightPromise;

  inflightPromise = (async () => {
    try {
      const manifestRes = await fetch("/ml/manifest.json", {
        cache: "no-cache",
      });
      if (!manifestRes.ok) return null;

      const manifest = await manifestRes.json();
      const modelPath = manifest?.categoryModel?.path;
      if (typeof modelPath !== "string" || !modelPath.startsWith("/ml/")) {
        return null;
      }

      const modelRes = await fetch(modelPath, {
        cache: "force-cache",
      });
      if (!modelRes.ok) return null;

      const model = await modelRes.json();
      if (!model || !Array.isArray(model.classes) || !Array.isArray(model.vocab)) {
        return null;
      }

      cachedModel = model;
      return cachedModel;
    } catch {
      return null;
    } finally {
      inflightPromise = null;
    }
  })();

  return inflightPromise;
}
