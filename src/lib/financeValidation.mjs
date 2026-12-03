export const MAX_FINANCE_AMOUNT = 2_147_483_647;
export const WIB_OFFSET_MS = 7 * 60 * 60 * 1000;
export const ALLOWED_ALLOWANCE_FREQUENCIES = new Set(["weekly", "monthly", "semester"]);

const DATE_ONLY_PATTERN = /^(\d{4})-(\d{2})-(\d{2})$/;

export const toYearMonthCode = (year, month) => year * 100 + month;

export const addMonthsToPeriod = ({ year, month }, deltaMonths) => {
  const zeroBased = year * 12 + (month - 1) + deltaMonths;
  return {
    year: Math.floor(zeroBased / 12),
    month: (zeroBased % 12) + 1,
  };
};

export const getAllowanceRange = (allowance) => {
  if (!allowance) return null;
  const startYear = Number(allowance.year);
  const startMonth = Number(allowance.month);
  const endYear = Number(allowance.end_year ?? allowance.year);
  const endMonth = Number(allowance.end_month ?? allowance.month);
  return {
    startMonth,
    startYear,
    endMonth,
    endYear,
    startYm: Number(allowance.start_ym ?? toYearMonthCode(startYear, startMonth)),
    endYm: Number(allowance.end_ym ?? toYearMonthCode(endYear, endMonth)),
  };
};

const parseOptionalPeriodInt = (value, min, max, label) => {
  if (value === undefined || value === null || value === "") return { ok: true, value: null };
  const parsed = Number(value);
  if (!Number.isInteger(parsed) || parsed < min || parsed > max) {
    return { ok: false, error: `${label} tidak valid` };
  }
  return { ok: true, value: parsed };
};

export const parseAllowanceRange = ({
  frequency = "monthly",
  startMonth,
  startYear,
  endMonth,
  endYear,
  fallbackPeriod,
}) => {
  if (!ALLOWED_ALLOWANCE_FREQUENCIES.has(frequency)) {
    return { ok: false, error: "frequency is invalid" };
  }

  const parsedStartMonth = parseOptionalPeriodInt(startMonth, 1, 12, "Bulan mulai");
  if (!parsedStartMonth.ok) return parsedStartMonth;
  const parsedStartYear = parseOptionalPeriodInt(startYear, 1970, 3000, "Tahun mulai");
  if (!parsedStartYear.ok) return parsedStartYear;

  const resolvedStartMonth = parsedStartMonth.value ?? fallbackPeriod.month;
  const resolvedStartYear = parsedStartYear.value ?? fallbackPeriod.year;
  const startYm = toYearMonthCode(resolvedStartYear, resolvedStartMonth);

  if (frequency !== "semester") {
    return {
      ok: true,
      frequency,
      month: resolvedStartMonth,
      year: resolvedStartYear,
      endMonth: resolvedStartMonth,
      endYear: resolvedStartYear,
      startYm,
      endYm: startYm,
    };
  }

  const parsedEndMonth = parseOptionalPeriodInt(endMonth, 1, 12, "Bulan selesai");
  if (!parsedEndMonth.ok) return parsedEndMonth;
  const parsedEndYear = parseOptionalPeriodInt(endYear, 1970, 3000, "Tahun selesai");
  if (!parsedEndYear.ok) return parsedEndYear;

  const defaultEnd = addMonthsToPeriod(
    { year: resolvedStartYear, month: resolvedStartMonth },
    5,
  );
  const resolvedEndMonth = parsedEndMonth.value ?? defaultEnd.month;
  const resolvedEndYear = parsedEndYear.value ?? defaultEnd.year;
  const endYm = toYearMonthCode(resolvedEndYear, resolvedEndMonth);
  const monthSpan =
    (resolvedEndYear - resolvedStartYear) * 12 +
    (resolvedEndMonth - resolvedStartMonth) +
    1;

  if (monthSpan < 2 || monthSpan > 12) {
    return {
      ok: false,
      error: "Durasi periode semester harus antara 2 hingga 12 bulan.",
    };
  }

  return {
    ok: true,
    frequency,
    month: resolvedStartMonth,
    year: resolvedStartYear,
    endMonth: resolvedEndMonth,
    endYear: resolvedEndYear,
    startYm,
    endYm,
  };
};

export const getWibPeriod = (referenceDate = new Date()) => {
  const wibDate = new Date(referenceDate.getTime() + WIB_OFFSET_MS);

  return {
    month: wibDate.getUTCMonth() + 1,
    year: wibDate.getUTCFullYear(),
  };
};

export const getWibMonthKey = (referenceDate = new Date()) => {
  const { month, year } = getWibPeriod(referenceDate);
  return `${year}-${String(month).padStart(2, "0")}`;
};

export const parsePositiveAmount = (value) => {
  const number = Number(value);
  const amount = Math.round(number);

  if (!Number.isFinite(number) || amount <= 0 || amount > MAX_FINANCE_AMOUNT) {
    return { ok: false, error: "Nominal harus lebih dari 0 dan dalam batas wajar" };
  }

  return { ok: true, amount };
};

export const parseFinanceDate = (value) => {
  if (typeof value === "string") {
    const trimmed = value.trim();
    const dateOnlyMatch = DATE_ONLY_PATTERN.exec(trimmed);
    if (dateOnlyMatch) {
      const date = new Date(`${trimmed}T00:00:00+07:00`);
      if (Number.isNaN(date.getTime())) {
        return { ok: false, error: "Tanggal tidak valid" };
      }
      return {
        ok: true,
        date,
        month: Number(dateOnlyMatch[2]),
        year: Number(dateOnlyMatch[1]),
      };
    }
  }

  const date = value instanceof Date || typeof value === "string" ? new Date(value) : new Date(NaN);

  if (Number.isNaN(date.getTime())) {
    return { ok: false, error: "Tanggal tidak valid" };
  }

  return {
    ok: true,
    date,
    ...getWibPeriod(date),
  };
};

export const validateTextLength = (value, maxLength, fieldLabel, { required = false } = {}) => {
  const trimmed = typeof value === "string" ? value.trim() : "";

  if (required && !trimmed) {
    return { ok: false, error: `${fieldLabel} wajib diisi` };
  }

  if (trimmed.length > maxLength) {
    return { ok: false, error: `${fieldLabel} maksimal ${maxLength} karakter` };
  }

  return { ok: true, value: trimmed || null };
};

export const planExpenseBalanceChange = ({
  existingAmount,
  existingAllowanceId,
  nextAmount,
  targetAllowance,
}) => {
  const isSamePeriod = existingAllowanceId === targetAllowance.id;
  const difference = nextAmount - existingAmount;

  return {
    isSamePeriod,
    difference,
    refundAmount: isSamePeriod || !existingAllowanceId ? 0 : existingAmount,
    targetDeduction: isSamePeriod ? difference : nextAmount,
  };
};

export const decrementAllowanceRemainingAtomically = async (tx, userId, allowanceId, amount) => {
  if (amount <= 0) {
    if (amount < 0) {
      await tx.allowances.updateMany({
        where: { id: allowanceId, user_id: userId },
        data: {
          remaining: { increment: Math.abs(amount) },
          updated_at: new Date(),
        },
      });
    }
    return true;
  }

  const updated = await tx.allowances.updateMany({
    where: {
      id: allowanceId,
      user_id: userId,
      remaining: { gte: amount },
    },
    data: {
      remaining: { decrement: amount },
      updated_at: new Date(),
    },
  });

  return updated.count === 1;
};

export const findAllowanceCoveringPeriod = async (
  tx,
  userId,
  { month, year },
) => {
  const targetYm = toYearMonthCode(year, month);
  return tx.allowances.findFirst({
    where: {
      user_id: userId,
      OR: [
        { start_ym: { lte: targetYm }, end_ym: { gte: targetYm } },
        { start_ym: null, month, year },
      ],
    },
    orderBy: [{ start_ym: "desc" }, { created_at: "asc" }],
  });
};

export const findOverlappingAllowance = async (
  tx,
  userId,
  { startYm, endYm, excludeAllowanceId = null },
) => {
  const candidates = await tx.allowances.findMany({
    where: {
      user_id: userId,
      ...(excludeAllowanceId ? { id: { not: excludeAllowanceId } } : {}),
    },
    orderBy: [{ year: "asc" }, { month: "asc" }],
  });

  return (
    candidates.find((candidate) => {
      const range = getAllowanceRange(candidate);
      return range.startYm <= endYm && range.endYm >= startYm;
    }) ?? null
  );
};

export const findLinkedTransactionsOutsideRange = async (
  tx,
  userId,
  allowanceId,
  { startYm, endYm },
) => {
  const [expenses, incomes] = await Promise.all([
    tx.expenses.findMany({
      where: { user_id: userId, allowance_id: allowanceId },
      select: { date: true },
    }),
    tx.additional_incomes.findMany({
      where: { user_id: userId, allowance_id: allowanceId },
      select: { date: true },
    }),
  ]);

  const isOutside = (date) => {
    const period = getWibPeriod(date);
    const ym = toYearMonthCode(period.year, period.month);
    return ym < startYm || ym > endYm;
  };

  return expenses.some((row) => isOutside(row.date)) || incomes.some((row) => isOutside(row.date));
};

export const findOrCreateAllowanceForPeriod = async (
  tx,
  userId,
  { month, year, amount = 0, remaining = 0, frequency = "monthly" },
) => {
  const existing = await findAllowanceCoveringPeriod(tx, userId, { month, year });
  if (existing) return { allowance: existing, created: false };

  const ym = toYearMonthCode(year, month);

  try {
    const created = await tx.allowances.create({
      data: {
        user_id: userId,
        month,
        year,
        end_month: month,
        end_year: year,
        start_ym: ym,
        end_ym: ym,
        amount,
        remaining,
        frequency,
      },
    });
    return { allowance: created, created: true };
  } catch (error) {
    if (error?.code === "P2002") {
      const winner = await findAllowanceCoveringPeriod(tx, userId, { month, year });
      if (winner) return { allowance: winner, created: false };
    }
    throw error;
  }
};
