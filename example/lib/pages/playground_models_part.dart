part of 'playground_page.dart';

class _ExpressionItem {
  final TextEditingController controller;
  bool isVisible = true;

  _ExpressionItem({String text = ''})
    : controller = TextEditingController(text: text);

  void dispose() => controller.dispose();
}

class _AnnotationItem {
  final String type; // 'point' | 'vline' | 'hline' | 'text'
  final TextEditingController a;
  final TextEditingController b;
  final TextEditingController c;
  final TextEditingController d;

  _AnnotationItem({required this.type})
    : a = TextEditingController(),
      b = TextEditingController(),
      c = TextEditingController(),
      d = TextEditingController();

  PlotAnnotation toAnnotation() {
    switch (type) {
      case 'point':
        return PointAnnotation(
          x: double.tryParse(a.text) ?? 0,
          y: double.tryParse(b.text) ?? 0,
          label: c.text.isEmpty ? null : c.text,
        );
      case 'vline':
        return VerticalLineAnnotation(
          x: double.tryParse(a.text) ?? 0,
          label: b.text.isEmpty ? null : b.text,
        );
      case 'hline':
        return HorizontalLineAnnotation(
          y: double.tryParse(a.text) ?? 0,
          label: b.text.isEmpty ? null : b.text,
        );
      case 'text':
      default:
        return TextAnnotation(
          x: double.tryParse(a.text) ?? 0,
          y: double.tryParse(b.text) ?? 0,
          text: c.text,
        );
    }
  }

  void dispose() {
    a.dispose();
    b.dispose();
    c.dispose();
    d.dispose();
  }
}

class _DraggableItem {
  final TextEditingController xParam;
  final TextEditingController yParam;

  _DraggableItem()
    : xParam = TextEditingController(),
      yParam = TextEditingController();

  DraggablePoint toDraggablePoint() => DraggablePoint(
    xParam: xParam.text.isEmpty ? 'x' : xParam.text,
    yParam: yParam.text.isEmpty ? 'y' : yParam.text,
  );

  void dispose() {
    xParam.dispose();
    yParam.dispose();
  }
}
