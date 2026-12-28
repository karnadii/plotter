class Shape {
  const Shape();
  const factory Shape.other() = Shape;
  static const count = 3;
  static int status = 2;
  final int width = 1;
  static int get current => 4;
  static void set current(int value) {}
  static void refresh() {}
}

extension ShapeSizing on Shape {
  int get size => 1;
  set size(int value) {}
  static int get maxSize => 10;
}
