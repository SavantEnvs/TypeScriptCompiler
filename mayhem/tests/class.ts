class Point<T extends number = number> {
    constructor(public x: T, private y?: T) {}
    get len(): number { return Math.sqrt(this.x * this.x + (this.y ?? 0)); }
    static origin = new Point(0, 0);
}
interface Shape { area(): number; name: string }
enum Color { Red, Green = 5, Blue }
