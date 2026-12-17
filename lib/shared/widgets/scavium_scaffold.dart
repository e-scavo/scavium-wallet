import 'package:flutter/material.dart';

class ScaviumScaffold extends StatelessWidget {
  final Widget child;
  final PreferredSizeWidget? appBar;
  final bool useSafeArea;
  final double? maxContentWidth;

  const ScaviumScaffold({
    super.key,
    required this.child,
    this.appBar,
    this.useSafeArea = true,
    this.maxContentWidth,
  });

  @override
  Widget build(BuildContext context) {
    final content =
        maxContentWidth == null
            ? child
            : Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxContentWidth!),
                child: SizedBox(width: double.infinity, child: child),
              ),
            );
    final body = useSafeArea ? SafeArea(child: content) : content;

    return Scaffold(appBar: appBar, body: body);
  }
}
