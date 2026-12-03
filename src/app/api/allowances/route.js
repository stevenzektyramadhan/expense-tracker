import prisma, { transactionOptions } from "@/lib/prisma";
import {
  findAllowanceCoveringPeriod,
  findLinkedTransactionsOutsideRange,
  findOrCreateAllowanceForPeriod,
  findOverlappingAllowance,
  getAllowanceRange,
  getWibPeriod,
  parseAllowanceRange,
  parsePositiveAmount,
} from "@/lib/financeValidation.mjs";
import { requireAllowedMutationOrigin } from "@/lib/mutationOrigin";
import { requireAuthenticatedUser } from "@/lib/supabaseServer";

const MONTH_NAMES_ID = [
  "Januari",
  "Februari",
  "Maret",
  "April",
  "Mei",
  "Juni",
  "Juli",
  "Agustus",
  "September",
  "Oktober",
  "November",
  "Desember",
];

const serializeAllowance = (allowance) => {
  const range = getAllowanceRange(allowance);
  return {
    ...allowance,
    end_month: range.endMonth,
    end_year: range.endYear,
    start_ym: range.startYm,
    end_ym: range.endYm,
    amount: allowance.amount.toString(),
    remaining: allowance.remaining.toString(),
  };
};

const getCurrentPeriod = () => getWibPeriod();

export async function POST(req) {
  try {
    const { user, authMethod, errorResponse } = await requireAuthenticatedUser(req);
    if (errorResponse) return errorResponse;
    const originError = requireAllowedMutationOrigin(req, authMethod);
    if (originError) return originError;

    const { amount } = await req.json();
    const parsedAmount = parsePositiveAmount(amount);
    if (!parsedAmount.ok) {
      return new Response(JSON.stringify({ error: parsedAmount.error }), { status: 400 });
    }

    const { month, year } = getCurrentPeriod();
    const allowance = await prisma.$transaction(async (tx) => {
      const { allowance: resolved } = await findOrCreateAllowanceForPeriod(tx, user.id, {
        month,
        year,
        amount: parsedAmount.amount,
        remaining: parsedAmount.amount,
      });
      return resolved;
    }, transactionOptions);

    return new Response(JSON.stringify(serializeAllowance(allowance)), { status: 200 });
  } catch (error) {
    console.error("Allowances POST error:", error);
    return new Response(JSON.stringify({ error: "Terjadi kesalahan pada server." }), { status: 500 });
  }
}

export async function GET(req) {
  try {
    const { user, errorResponse } = await requireAuthenticatedUser(req);
    if (errorResponse) return errorResponse;

    const { month, year } = getCurrentPeriod();
    const allowance = await findAllowanceCoveringPeriod(prisma, user.id, { month, year });

    return new Response(JSON.stringify(allowance ? serializeAllowance(allowance) : null), { status: 200 });
  } catch (error) {
    console.error("Allowances GET error:", error);
    return new Response(JSON.stringify({ error: "Terjadi kesalahan pada server." }), { status: 500 });
  }
}

export async function PUT(req) {
  try {
    const { user, authMethod, errorResponse } = await requireAuthenticatedUser(req);
    if (errorResponse) return errorResponse;
    const originError = requireAllowedMutationOrigin(req, authMethod);
    if (originError) return originError;

    const {
      amount,
      frequency = "monthly",
      startMonth,
      startYear,
      endMonth,
      endYear,
    } = await req.json();
    const parsedAmount = parsePositiveAmount(amount);
    if (!parsedAmount.ok) {
      return new Response(JSON.stringify({ error: parsedAmount.error }), { status: 400 });
    }

    const currentPeriod = getCurrentPeriod();
    const parsedRange = parseAllowanceRange({
      frequency,
      startMonth,
      startYear,
      endMonth,
      endYear,
      fallbackPeriod: currentPeriod,
    });
    if (!parsedRange.ok) {
      return new Response(JSON.stringify({ error: parsedRange.error }), { status: 400 });
    }

    const result = await prisma.$transaction(async (tx) => {
      const existing = await findAllowanceCoveringPeriod(tx, user.id, currentPeriod);
      const overlapping = await findOverlappingAllowance(tx, user.id, {
        startYm: parsedRange.startYm,
        endYm: parsedRange.endYm,
        excludeAllowanceId: existing?.id ?? null,
      });

      if (overlapping) {
        const overlapLabel = `${MONTH_NAMES_ID[(overlapping.month - 1) % 12] || overlapping.month} ${overlapping.year}`;
        return {
          status: 409,
          payload: {
            error: `Rentang periode uang saku bertabrakan dengan periode ${overlapLabel} yang sudah ada.`,
          },
        };
      }

      if (!existing) {
        const created = await tx.allowances.create({
          data: {
            user_id: user.id,
            month: parsedRange.month,
            year: parsedRange.year,
            end_month: parsedRange.endMonth,
            end_year: parsedRange.endYear,
            start_ym: parsedRange.startYm,
            end_ym: parsedRange.endYm,
            amount: parsedAmount.amount,
            remaining: parsedAmount.amount,
            frequency: parsedRange.frequency,
          },
        });
        return { status: 200, payload: serializeAllowance(created) };
      }

      const existingRange = getAllowanceRange(existing);
      if (
        parsedRange.startYm > existingRange.startYm ||
        parsedRange.endYm < existingRange.endYm
      ) {
        const hasOutside = await findLinkedTransactionsOutsideRange(tx, user.id, existing.id, parsedRange);
        if (hasOutside) {
          return {
            status: 400,
            payload: {
              error: "Rentang periode tidak dapat dipersempit karena sudah ada transaksi di luar periode baru.",
            },
          };
        }
      }

      const [incomes, expenses] = await Promise.all([
        tx.additional_incomes.aggregate({
          where: { user_id: user.id, allowance_id: existing.id },
          _sum: { amount: true },
        }),
        tx.expenses.aggregate({
          where: { user_id: user.id, allowance_id: existing.id },
          _sum: { amount: true },
        }),
      ]);
      const additionalIncomeTotal = incomes._sum.amount ?? 0;
      const expenseTotal = expenses._sum.amount ?? 0;
      const nextAmount = parsedAmount.amount + additionalIncomeTotal;
      const nextRemaining = nextAmount - expenseTotal;

      if (nextRemaining < 0) {
        return {
          status: 400,
          payload: {
            error: "Nominal uang saku terlalu kecil untuk pengeluaran yang sudah tercatat.",
            minimumBaseAmount: Math.max(expenseTotal - additionalIncomeTotal, 1),
            expenseTotal,
            additionalIncomeTotal,
          },
        };
      }

      const allowance = await tx.allowances.update({
        where: { id: existing.id },
        data: {
          month: parsedRange.month,
          year: parsedRange.year,
          end_month: parsedRange.endMonth,
          end_year: parsedRange.endYear,
          start_ym: parsedRange.startYm,
          end_ym: parsedRange.endYm,
          amount: nextAmount,
          remaining: nextRemaining,
          frequency: parsedRange.frequency,
          updated_at: new Date(),
        },
      });
      return { status: 200, payload: serializeAllowance(allowance) };
    }, transactionOptions);

    return new Response(JSON.stringify(result.payload), { status: result.status });
  } catch (error) {
    console.error("Allowances PUT error:", error);
    return new Response(JSON.stringify({ error: "Terjadi kesalahan pada server." }), { status: 500 });
  }
}
