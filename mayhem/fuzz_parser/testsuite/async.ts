import { a, b as c } from "./mod";
export async function* gen<T>(it: AsyncIterable<T>): AsyncGenerator<T> {
    for await (const x of it) { try { yield x; } catch (e) { throw e; } finally { } }
}
const fn = (x: number) => (y: number): number => x ** y;
label: for (let i = 0; i < 3; i++) { if (i) continue label; else break; }
/** @param x the value */ declare function g(x: number): void;
const r = /ab+c/gi.test("abbc"); const o = { a: 1, "b": 2, [c]: 3, get d() { return 4; } };
