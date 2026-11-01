import { getWibMonthKey } from "./financeValidation.mjs";

export const resolveSelectedSummaryMonth = (
  monthlyData,
  currentSelection = "",
  referenceDate = new Date(),
) => {
  if (monthlyData.some((month) => month.key === currentSelection)) {
    return currentSelection;
  }

  const currentMonthKey = getWibMonthKey(referenceDate);
  if (monthlyData.some((month) => month.key === currentMonthKey)) {
    return currentMonthKey;
  }

  return monthlyData[0]?.key || "";
};
