import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

class ZoomablePdfPages extends StatefulWidget {
  const ZoomablePdfPages({super.key, required this.pages});
  final List<PdfPreviewPageData> pages;

  @override
  State<ZoomablePdfPages> createState() => _ZoomablePdfPagesState();
}

class _ZoomablePdfPagesState extends State<ZoomablePdfPages> {
  final transform = TransformationController();
  Offset tapPosition = Offset.zero;

  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => GestureDetector(
      onDoubleTapDown: (details) => tapPosition = details.localPosition,
      onDoubleTap: () {
        transform.value = transform.value.getMaxScaleOnAxis() > 1.01
            ? Matrix4.identity()
            : (Matrix4.identity()
                ..setEntry(0, 0, 2.5)
                ..setEntry(1, 1, 2.5)
                ..setEntry(0, 3, -tapPosition.dx * 1.5)
                ..setEntry(1, 3, -tapPosition.dy * 1.5));
      },
      child: InteractiveViewer(
        transformationController: transform,
        constrained: false,
        alignment: Alignment.topLeft,
        minScale: 1,
        maxScale: 5,
        child: SizedBox(
          width: constraints.maxWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final page in widget.pages)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
                    child: AspectRatio(
                      aspectRatio: page.aspectRatio,
                      child: ColoredBox(
                        color: Colors.white,
                        child: Image(
                          image: page.image,
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
