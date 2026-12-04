// Hallmark · component: category suggestion chip · Calm Ledger · controlled presentation only
import { Check, Sparkles } from "lucide-react";

export default function CategorySuggestionChip({
  suggestion,
  currentCategory,
  onApply,
  disabled = false,
}) {
  if (!suggestion?.category) return null;

  const isApplied = currentCategory === suggestion.category;
  const confidencePercent = Math.round((suggestion.confidence || 0) * 100);
  const sourceLabel =
    suggestion.source === "history"
      ? "dari riwayat"
      : `${confidencePercent}% yakin`;

  return (
    <div
      className="mt-2 flex flex-wrap items-center gap-2"
      role="status"
      aria-live="polite"
    >
      <button
        type="button"
        disabled={disabled || isApplied}
        onClick={() => onApply(suggestion.category)}
        aria-label={
          isApplied
            ? `Kategori sudah sesuai saran: ${suggestion.category}`
            : `Terapkan saran kategori ${suggestion.category}`
        }
        className="inline-flex min-h-11 items-center gap-2 rounded-[var(--radius-pill)] border border-[var(--color-primary)] bg-[var(--color-primary-soft)] px-3.5 text-sm font-semibold text-[var(--color-primary-strong)] transition-colors duration-[var(--motion-standard)] hover:bg-[var(--color-primary)] hover:text-[var(--color-primary-foreground,white)] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--color-focus)] disabled:cursor-default disabled:opacity-80"
      >
        {isApplied ? (
          <Check className="size-4 shrink-0" aria-hidden="true" />
        ) : (
          <Sparkles className="size-4 shrink-0" aria-hidden="true" />
        )}
        <span>
          {isApplied
            ? `Sesuai saran: ${suggestion.category}`
            : `Saran: ${suggestion.category}`}
        </span>
      </button>
      <span className="text-xs text-[var(--color-text-muted)]">
        {isApplied ? "Kategori terpilih" : `Ketuk untuk pilih (${sourceLabel})`}
      </span>
    </div>
  );
}
