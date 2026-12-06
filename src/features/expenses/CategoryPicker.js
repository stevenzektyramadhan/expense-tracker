// Hallmark · component: category picker · Calm Ledger · controlled presentation only
import FormField from "@/components/ui/FormField";
import { DEFAULT_EXPENSE_CATEGORIES } from "@/lib/finance";

export default function CategoryPicker({
  category,
  categoryRef,
  disabled,
  error,
  frequentCategories = [],
  onChoiceChange,
  onCustomChange,
}) {
  const frequentValid = frequentCategories.filter((name) =>
    DEFAULT_EXPENSE_CATEGORIES.includes(name),
  );
  const orderedCategories = [
    ...frequentValid,
    ...DEFAULT_EXPENSE_CATEGORIES.filter(
      (name) => !frequentValid.includes(name),
    ),
  ];

  return (
    <section className="bg-[var(--color-surface)] p-4 sm:p-5">
      <FormField
        id="expense-category"
        label="Kategori"
        required
        error={error}
        helperText="Pilih kategori yang paling sesuai."
      >
        <div
          id="expense-category"
          role="radiogroup"
          aria-label="Kategori pengeluaran"
          className="flex flex-wrap gap-2"
        >
          {orderedCategories.map((categoryName, index) => {
            const isSelected = category.choice === categoryName;
            return (
              <button
                key={categoryName}
                ref={index === 0 ? categoryRef : undefined}
                type="button"
                role="radio"
                aria-checked={isSelected}
                disabled={disabled}
                onClick={() => onChoiceChange(categoryName)}
                className="min-h-11 rounded-[var(--radius-pill)] border border-[var(--color-border-strong)] bg-[var(--color-surface-raised)] px-3.5 text-sm font-semibold text-[var(--color-text)] transition-colors hover:border-[var(--color-primary)] hover:bg-[var(--color-primary-soft)] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--color-focus)] active:bg-[var(--color-primary-soft)] disabled:cursor-not-allowed disabled:opacity-60 aria-checked:border-[var(--color-primary)] aria-checked:bg-[var(--color-primary-soft)] aria-checked:text-[var(--color-primary-strong)]"
              >
                {categoryName}
              </button>
            );
          })}
        </div>
      </FormField>

      {category.choice === "Lainnya" ? (
        <div className="mt-3">
          <FormField
            id="expense-custom-category"
            label="Nama kategori lain"
            helperText="Kosongkan untuk menyimpan sebagai Lainnya."
          >
            <input
              type="text"
              name="customCategory"
              value={category.custom}
              onChange={(event) => onCustomChange(event.target.value)}
              disabled={disabled}
              autoComplete="off"
              placeholder="Contoh: Pendidikan"
              className="scroll-mb-48"
            />
          </FormField>
        </div>
      ) : null}
    </section>
  );
}
