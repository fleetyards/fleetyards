import downloadJs from "downloadjs";

// Excel reads a file without one as the system codepage, which mojibakes every
// non-ASCII name and empties CJK headers.
const BOM = "\uFEFF";

export const downloadCsv = (filename: string, csv: string) =>
  downloadJs(
    new Blob([BOM + csv], { type: "text/csv;charset=utf-8" }),
    filename,
    "text/csv",
  );
