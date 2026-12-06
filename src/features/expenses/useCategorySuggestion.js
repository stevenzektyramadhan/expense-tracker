"use client";

import { useEffect, useState } from "react";
import { predictCategory } from "@/lib/ml/categoryModel.mjs";
import { loadCategoryModel } from "@/lib/ml/loadCategoryModel";

const ML_CATEGORY_SUGGEST_ENABLED =
  process.env.NEXT_PUBLIC_ML_CATEGORY_SUGGEST === "true";

const DEBOUNCE_MS = 250;

/**
 * Hook saran kategori berbasis deskripsi pengeluaran (debounced, lazy-load).
 * Tidak pernah mengubah pilihan kategori user secara otomatis.
 */
export default function useCategorySuggestion({
  description,
  userHistory = [],
  enabled = ML_CATEGORY_SUGGEST_ENABLED,
}) {
  const [resultState, setResultState] = useState(null);
  const trimmed = typeof description === "string" ? description.trim() : "";

  useEffect(() => {
    if (!enabled || trimmed.length < 2) {
      return undefined;
    }

    let cancelled = false;
    const timerId = setTimeout(async () => {
      const model = await loadCategoryModel();
      if (cancelled) return;

      const result = predictCategory(trimmed, model, { userHistory });
      if (cancelled) return;

      if (result.category) {
        setResultState({
          forText: trimmed,
          category: result.category,
          confidence: result.confidence,
          source: result.source,
        });
      } else {
        setResultState(null);
      }
    }, DEBOUNCE_MS);

    return () => {
      cancelled = true;
      clearTimeout(timerId);
    };
  }, [trimmed, userHistory, enabled]);

  const suggestion =
    enabled && trimmed.length >= 2 && resultState?.forText === trimmed
      ? resultState
      : null;

  return { suggestion, isEnabled: enabled };
}
