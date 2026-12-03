"use client";

import { useEffect, useRef, useState } from "react";

import Button from "@/components/ui/Button";
import Dialog from "@/components/ui/Dialog";
import FormField from "@/components/ui/FormField";
import StatusBanner from "@/components/ui/StatusBanner";
import { authenticatedFetch } from "@/lib/authenticatedFetch";
import { formatRupiah, parseRupiah } from "@/lib/utils";

const MONTH_OPTIONS = [
  { value: 1, label: "Januari" },
  { value: 2, label: "Februari" },
  { value: 3, label: "Maret" },
  { value: 4, label: "April" },
  { value: 5, label: "Mei" },
  { value: 6, label: "Juni" },
  { value: 7, label: "Juli" },
  { value: 8, label: "Agustus" },
  { value: 9, label: "September" },
  { value: 10, label: "Oktober" },
  { value: 11, label: "November" },
  { value: 12, label: "Desember" },
];

const addMonths = (year, month, delta) => {
  const total = year * 12 + (month - 1) + delta;
  return {
    year: Math.floor(total / 12),
    month: (total % 12) + 1,
  };
};

export default function AllowanceModal({
  isOpen,
  onClose,
  onSaved,
  initialAmount = 0,
  initialFrequency = "monthly",
  initialAllowance = null,
}) {
  const [displayAmount, setDisplayAmount] = useState("");
  const [frequency, setFrequency] = useState("monthly");
  const [startMonth, setStartMonth] = useState(() => new Date().getMonth() + 1);
  const [startYear, setStartYear] = useState(() => new Date().getFullYear());
  const [endMonth, setEndMonth] = useState(() => addMonths(new Date().getFullYear(), new Date().getMonth() + 1, 5).month);
  const [endYear, setEndYear] = useState(() => addMonths(new Date().getFullYear(), new Date().getMonth() + 1, 5).year);
  const [loading, setLoading] = useState(false);
  const [amountError, setAmountError] = useState("");
  const [formError, setFormError] = useState("");
  const amountInputRef = useRef(null);

  useEffect(() => {
    if (!isOpen) return;

    const now = new Date();
    const resolvedStartMonth = Number(initialAllowance?.month) || now.getMonth() + 1;
    const resolvedStartYear = Number(initialAllowance?.year) || now.getFullYear();
    const defaultEnd = addMonths(resolvedStartYear, resolvedStartMonth, 5);
    const hasSemesterEnd =
      initialAllowance?.frequency === "semester" &&
      Number(initialAllowance?.end_month) &&
      Number(initialAllowance?.end_year);

    setDisplayAmount(initialAmount > 0 ? formatRupiah(initialAmount) : "");
    setFrequency(initialFrequency || "monthly");
    setStartMonth(resolvedStartMonth);
    setStartYear(resolvedStartYear);
    setEndMonth(hasSemesterEnd ? Number(initialAllowance.end_month) : defaultEnd.month);
    setEndYear(hasSemesterEnd ? Number(initialAllowance.end_year) : defaultEnd.year);
    setAmountError("");
    setFormError("");
  }, [initialAllowance, initialAmount, initialFrequency, isOpen]);

  const handleAmountChange = (event) => {
    const numericValue = parseRupiah(event.target.value);
    setDisplayAmount(numericValue > 0 ? formatRupiah(numericValue) : "");
    if (amountError) setAmountError("");
    if (formError) setFormError("");
  };

  const semesterSpanMonths =
    (endYear - startYear) * 12 + (endMonth - startMonth) + 1;
  const numericAmountValue = parseRupiah(displayAmount);
  const currentYear = new Date().getFullYear();
  const yearOptions = Array.from({ length: 4 }, (_, index) => currentYear - 1 + index);

  const handleSave = async (event) => {
    event.preventDefault();
    const numericAmount = parseRupiah(displayAmount);

    if (numericAmount <= 0) {
      setAmountError("Nominal belum valid. Masukkan jumlah lebih dari Rp0.");
      return;
    }

    if (frequency === "semester" && (semesterSpanMonths < 2 || semesterSpanMonths > 12)) {
      setFormError("Durasi periode semester harus antara 2 hingga 12 bulan.");
      return;
    }

    setLoading(true);
    setFormError("");

    try {
      const response = await authenticatedFetch("/api/allowances", {
        method: "PUT",
        headers: {
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          amount: numericAmount,
          frequency,
          ...(frequency === "semester"
            ? { startMonth, startYear, endMonth, endYear }
            : {}),
        }),
      });

      const payload = await response.json().catch(() => ({}));
      if (!response.ok) {
        throw new Error(payload.error || "Uang saku belum dapat disimpan.");
      }

      onSaved();
      onClose();
    } catch (error) {
      console.error("Error saving allowance:", error.message);
      setFormError(
        error.message || "Uang saku belum dapat disimpan. Coba lagi.",
      );
    } finally {
      setLoading(false);
    }
  };

  return (
    <Dialog
      open={isOpen}
      onClose={onClose}
      preventClose={loading}
      initialFocusRef={amountInputRef}
      size="sm"
      title="Atur uang saku"
      description="Nominal ini menjadi dasar saldo untuk periode yang dipilih."
      footer={
        <>
          <Button
            type="button"
            variant="secondary"
            onClick={onClose}
            disabled={loading}
          >
            Batal
          </Button>
          <Button
            type="submit"
            form="allowance-form"
            isLoading={loading}
            loadingLabel="Menyimpan…"
          >
            Simpan uang saku
          </Button>
        </>
      }
    >
      <form id="allowance-form" className="grid gap-3" onSubmit={handleSave}>
        {formError ? (
          <StatusBanner tone="error" title="Uang saku belum tersimpan">
            {formError}
          </StatusBanner>
        ) : null}

        <FormField
          label="Nominal"
          id="allowance-amount"
          required
          error={amountError}
          helperText="Masukkan jumlah sebelum pendapatan tambahan."
        >
          <input
            ref={amountInputRef}
            type="text"
            inputMode="numeric"
            value={displayAmount}
            onChange={handleAmountChange}
            placeholder="Rp0"
            disabled={loading}
          />
        </FormField>

        <FormField label="Periode" id="allowance-frequency" required>
          <select
            value={frequency}
            onChange={(event) => {
              const nextFrequency = event.target.value;
              setFrequency(nextFrequency);
              if (nextFrequency === "semester" && semesterSpanMonths < 2) {
                const defaultEnd = addMonths(startYear, startMonth, 5);
                setEndMonth(defaultEnd.month);
                setEndYear(defaultEnd.year);
              }
              if (formError) setFormError("");
            }}
            disabled={loading}
          >
            <option value="monthly">Bulanan</option>
            <option value="weekly">Mingguan</option>
            <option value="semester">Semesteran</option>
          </select>
        </FormField>

        {frequency === "semester" ? (
          <div className="grid gap-3 rounded-[var(--radius-control)] border border-[var(--color-border)] bg-[var(--color-surface-subtle)]/60 p-3">
            <div className="grid gap-2">
              <span className="text-xs font-semibold text-[var(--color-text)]">
                Mulai semester
              </span>
              <div className="grid grid-cols-2 gap-2">
                <select
                  aria-label="Bulan mulai semester"
                  value={startMonth}
                  onChange={(event) => {
                    const nextMonth = Number(event.target.value);
                    const nextEnd = addMonths(startYear, nextMonth, 5);
                    setStartMonth(nextMonth);
                    setEndMonth(nextEnd.month);
                    setEndYear(nextEnd.year);
                    if (formError) setFormError("");
                  }}
                  disabled={loading}
                >
                  {MONTH_OPTIONS.map((opt) => (
                    <option key={opt.value} value={opt.value}>
                      {opt.label}
                    </option>
                  ))}
                </select>
                <select
                  aria-label="Tahun mulai semester"
                  value={startYear}
                  onChange={(event) => {
                    const nextYear = Number(event.target.value);
                    const nextEnd = addMonths(nextYear, startMonth, 5);
                    setStartYear(nextYear);
                    setEndMonth(nextEnd.month);
                    setEndYear(nextEnd.year);
                    if (formError) setFormError("");
                  }}
                  disabled={loading}
                >
                  {yearOptions.map((yr) => (
                    <option key={yr} value={yr}>
                      {yr}
                    </option>
                  ))}
                </select>
              </div>
            </div>

            <div className="grid gap-2">
              <span className="text-xs font-semibold text-[var(--color-text)]">
                Selesai semester
              </span>
              <div className="grid grid-cols-2 gap-2">
                <select
                  aria-label="Bulan selesai semester"
                  value={endMonth}
                  onChange={(event) => {
                    setEndMonth(Number(event.target.value));
                    if (formError) setFormError("");
                  }}
                  disabled={loading}
                >
                  {MONTH_OPTIONS.map((opt) => (
                    <option key={opt.value} value={opt.value}>
                      {opt.label}
                    </option>
                  ))}
                </select>
                <select
                  aria-label="Tahun selesai semester"
                  value={endYear}
                  onChange={(event) => {
                    setEndYear(Number(event.target.value));
                    if (formError) setFormError("");
                  }}
                  disabled={loading}
                >
                  {yearOptions.map((yr) => (
                    <option key={yr} value={yr}>
                      {yr}
                    </option>
                  ))}
                </select>
              </div>
            </div>

            <p className="text-xs text-[var(--color-text-muted)]">
              {semesterSpanMonths >= 2 && semesterSpanMonths <= 12
                ? numericAmountValue > 0
                  ? `Durasi ${semesterSpanMonths} bulan · ~${formatRupiah(Math.round(numericAmountValue / semesterSpanMonths))}/bulan`
                  : `Durasi ${semesterSpanMonths} bulan`
                : "Pilih bulan selesai 2–12 bulan dari bulan mulai."}
            </p>
          </div>
        ) : null}
      </form>
    </Dialog>
  );
}
