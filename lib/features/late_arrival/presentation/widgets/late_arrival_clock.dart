import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/device/trusted_time_providers.dart';

/// Builds with the time of day, and again once [changesAt] has passed, so a
/// view that depends on the work start (the open form, the check-in lock
/// notice) updates on its own while it stays open.
///
/// The time is the trusted clock's, the one check-in uses, falling back to
/// the device clock while no trusted time is available. It is read when the
/// widget starts and when [changesAt] is reached; in between it advances with
/// the device clock. Display only: the capture rule and the backend decide.
class LateArrivalClock extends ConsumerStatefulWidget {
  const LateArrivalClock({
    super.key,
    required this.changesAt,
    required this.builder,
  });

  /// The next moment the view changes, or null when it does not depend on
  /// the time of day.
  final DateTime? changesAt;

  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  ConsumerState<LateArrivalClock> createState() => _LateArrivalClockState();
}

class _LateArrivalClockState extends ConsumerState<LateArrivalClock> {
  /// The trusted clock minus the device clock at the last read.
  Duration _offset = Duration.zero;
  Timer? _timer;
  int _reads = 0;

  DateTime get _now => DateTime.now().add(_offset);

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(LateArrivalClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.changesAt != widget.changesAt) _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    final read = ++_reads;
    DateTime trusted;
    try {
      final service = await ref.read(trustedTimeServiceProvider.future);
      trusted = (await service.now()).toLocal();
    } on Object {
      trusted = DateTime.now();
    }
    if (!mounted || read != _reads) return;
    setState(() => _offset = trusted.difference(DateTime.now()));
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    final at = widget.changesAt;
    final now = _now;
    if (at == null || !now.isBefore(at)) return;
    _timer = Timer(at.difference(now), _read);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}
