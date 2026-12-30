type U = string | number | null | undefined;
function f(a: U, b: { x?: number[] } | null): string {
    if (a === null || a === undefined) return "none";
    const c = b?.x?.[0] ?? 10;
    switch (typeof a) { case "string": return a; default: return `${a + c}`; }
}
let big = 0xFFFFFFFFFFFFFFFFF; let arr = [1, , 3, ...[4, 5]];
