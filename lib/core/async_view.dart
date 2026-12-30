import 'package:flutter/material.dart';

import 'ui_kit.dart';

/// Yüklənmə, xəta (təkrar cəhd ilə) və nəticə vəziyyətlərini göstərir.
class AsyncView<T> extends StatefulWidget {
  const AsyncView({
    super.key,
    required this.load,
    required this.builder,
    this.loading,
  });

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;
  final Widget? loading;

  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  late Future<T> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  void _retry() {
    setState(() {
      _future = widget.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return widget.loading ??
              const Center(
                child: SizedBox(
                  height: 30,
                  width: 30,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
              );
        }
        if (snap.hasError) {
          return AppErrorState(
            message: snap.error.toString(),
            onRetry: _retry,
          );
        }
        return widget.builder(context, snap.data as T);
      },
    );
  }
}
