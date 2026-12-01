import 'dart:async';

import 'package:flutter/widgets.dart';

/// {@template inherited_stream}
/// An inherited widget for a [Stream], which updates its
/// dependencies when the [Stream] emits.
///
/// Dependents are notified whenever the [stream] emits, or
/// whenever the identity of the [stream] changes.
///
/// Multiple emissions are coalesced, so that dependents only rebuild once
/// even if the [stream] emits multiple times between two frames.
///
/// {@endtemplate}
class InheritedStream<T extends Stream<dynamic>> extends InheritedWidget {
  /// {@macro inherited_stream}
  const InheritedStream({
    required this.stream,
    required Widget child,
    Key? key,
  }) : super(key: key, child: child);

  /// The [Stream] object to which to subscribe.
  ///
  /// Whenever this object emits data, dependents registered with `watch` are
  /// rebuilt, and dependents registered with `select` are rebuilt if their
  /// selected value changed.
  ///
  /// When the widget is rebuilt with a [stream] that is not equal to the old
  /// one (as determined by the `==` operator), the old subscription is
  /// cancelled, the new [stream] is subscribed to, and dependents are
  /// notified as per usual.
  final T stream;

  @override
  bool updateShouldNotify(InheritedStream<T> oldWidget) {
    return oldWidget.stream != stream;
  }

  @override
  InheritedElement createElement() => _InheritedStreamElement<T>(this);
}

class _InheritedStreamElement<T extends Stream<dynamic>>
    extends InheritedElement {
  _InheritedStreamElement(InheritedStream<T> widget) : super(widget) {
    _subscription = widget.stream.listen((dynamic _) => _handleUpdate());
  }

  late StreamSubscription<dynamic> _subscription;

  @override
  InheritedStream<T> get widget => super.widget as InheritedStream<T>;

  bool _dirty = false;

  @override
  void update(InheritedStream<T> newWidget) {
    final oldStream = widget.stream;
    final newStream = newWidget.stream;
    if (oldStream != newStream) {
      _subscription.cancel();
      _subscription = newStream.listen((dynamic _) => _handleUpdate());
    }
    super.update(newWidget);
  }

  @override
  Widget build() {
    if (_dirty) notifyClients(widget);
    return super.build();
  }

  void _handleUpdate() {
    _dirty = true;
    markNeedsBuild();
  }

  @override
  void notifyClients(InheritedStream<T> oldWidget) {
    super.notifyClients(oldWidget);
    _dirty = false;
  }

  @override
  void updateDependencies(Element dependent, Object? aspect) {
    final existing = getDependencies(dependent);
    final dependency = existing is _Dependency<T> ? existing : _Dependency<T>();

    if (dependency.shouldClear) {
      dependency
        ..shouldClear = false
        ..listensToAll = false
        ..selectors.clear();
    }

    if (!dependency.clearScheduled) {
      dependency.clearScheduled = true;
      scheduleMicrotask(() {
        dependency
          ..clearScheduled = false
          ..shouldClear = true;
      });
    }

    if (aspect is _Selector<T, Object?>) {
      dependency.selectors.add(aspect);
    } else {
      dependency.listensToAll = true;
    }

    setDependencies(dependent, dependency);
  }

  @override
  void notifyDependent(InheritedStream<T> oldWidget, Element dependent) {
    final dependency = getDependencies(dependent);
    if (dependency is! _Dependency<T>) {
      super.notifyDependent(oldWidget, dependent);
      return;
    }

    final stream = widget.stream;
    if (dependency.listensToAll ||
        dependency.selectors.any((s) => s.hasChanged(stream))) {
      dependent.didChangeDependencies();
    }
  }

  @override
  void unmount() {
    _subscription.cancel();
    super.unmount();
  }
}

class _Dependency<T> {
  _Dependency();

  final List<_Selector<T, Object?>> selectors = [];
  bool listensToAll = false;
  bool shouldClear = false;
  bool clearScheduled = false;
}

class _Selector<T, S> {
  const _Selector(this.selector, this.value);

  final S Function(T stream) selector;
  final S value;

  bool hasChanged(T stream) => selector(stream) != value;
}

/// Extensions on [BuildContext] that expose helpers
/// for interacting with [InheritedStream] instances.
extension InheritedStreamContext on BuildContext {
  /// Returns the nearest [T] without listening to it.
  T read<T extends Stream<dynamic>>() => _streamElement<T>().widget.stream;

  /// Returns the nearest [T] and rebuilds this widget whenever it emits
  /// or when the underlying stream has changed.
  T watch<T extends Stream<dynamic>>() {
    final element = _streamElement<T>();
    dependOnInheritedElement(element);
    return element.widget.stream;
  }

  /// Returns the selected value [S] and rebuilds this widget only when a later
  /// emission results in a different selected value.
  S select<T extends Stream<dynamic>, S>(S Function(T stream) selector) {
    final element = _streamElement<T>();
    final selected = selector(element.widget.stream);
    dependOnInheritedElement(
      element,
      aspect: _Selector<T, S>(selector, selected),
    );
    return selected;
  }

  _InheritedStreamElement<T> _streamElement<T extends Stream<dynamic>>() {
    final element =
        getElementForInheritedWidgetOfExactType<InheritedStream<T>>();
    if (element == null) {
      throw FlutterError(
        'No InheritedStream<$T> found above ${widget.runtimeType}.\n'
        'Make sure the widget calling read/watch/select<$T> sits under an '
        'InheritedStream<$T> (not a subclass of it), and that the type '
        'arguments match exactly.',
      );
    }
    return element as _InheritedStreamElement<T>;
  }
}

/// {@template deferred_inherited_stream}
/// A variant of [InheritedStream] which supports a deferred subscription
/// to the [Stream].
///
/// See also:
///
/// * [InheritedStream], like [DeferredInheritedStream] but immediately
/// subscribes to the [Stream].
/// {@endtemplate}
abstract class DeferredInheritedStream<T extends Stream<dynamic>>
    extends InheritedWidget {
  /// {@macro deferred_inherited_stream}
  const DeferredInheritedStream({
    required this.deferredStream,
    required Widget child,
    Key? key,
  }) : super(key: key, child: child);

  /// The deferred [Stream] object to which to subscribe.
  final Future<T> deferredStream;

  @override
  bool updateShouldNotify(DeferredInheritedStream<T> oldWidget) {
    return oldWidget.deferredStream != deferredStream;
  }

  @override
  InheritedElement createElement() => _DeferredInheritedStreamElement<T>(this);
}

class _DeferredInheritedStreamElement<T extends Stream<dynamic>>
    extends InheritedElement {
  _DeferredInheritedStreamElement(
    DeferredInheritedStream<T> widget,
  ) : super(widget) {
    widget.deferredStream.then((stream) {
      _subscription = stream.listen((dynamic _) => _handleUpdate());
    });
  }

  StreamSubscription<dynamic>? _subscription;

  @override
  DeferredInheritedStream<T> get widget =>
      super.widget as DeferredInheritedStream<T>;

  bool _dirty = false;

  @override
  void update(DeferredInheritedStream<T> newWidget) {
    final oldStream = widget.deferredStream;
    final newStream = newWidget.deferredStream;
    if (oldStream != newStream) {
      _subscription?.cancel();
      newStream.then((stream) {
        _subscription = stream.listen((dynamic _) => _handleUpdate());
      });
    }
    super.update(newWidget);
  }

  @override
  Widget build() {
    if (_dirty) notifyClients(widget);
    return super.build();
  }

  void _handleUpdate() {
    _dirty = true;
    markNeedsBuild();
  }

  @override
  void notifyClients(DeferredInheritedStream<T> oldWidget) {
    super.notifyClients(oldWidget);
    _dirty = false;
  }

  @override
  void unmount() {
    _subscription?.cancel();
    super.unmount();
  }
}

/// {@template lazy_inherited_stream}
/// A variant of [InheritedStream] which creates and subscribes to its
/// [Stream] lazily.
///
/// The stream is created by calling [stream] the first time [value] is read
/// (or when the widget is first mounted, if [lazy] is false), and the widget
/// subscribes to it at that moment. Dependents are then notified whenever
/// the stream emits.
///
/// The created stream is kept by the element, so it survives rebuilds of
/// this widget as long as the new [stream] function is equal (`==`) to the
/// old one. Pass a stable function, such as a method tear-off or a function
/// stored in a field. An inline closure (`stream: () => ...` inside a
/// `build` method) is a new object on every rebuild, so it would be treated
/// as a new stream each time.
///
/// When [stream] changes, the old subscription is cancelled, dependents are
/// notified, and the new stream is created the next time [value] is read
/// (or immediately, if [lazy] is false).
///
/// See also:
///
/// * [InheritedStream], like [LazyInheritedStream] but subscribes to an
/// existing [Stream] immediately.
/// {@endtemplate}
abstract class LazyInheritedStream<T extends Stream<dynamic>>
    extends InheritedWidget {
  /// {@macro lazy_inherited_stream}
  LazyInheritedStream({
    required this.stream,
    required Widget child,
    this.lazy = true,
    Key? key,
  })  : _value = _LazyValue<T>(stream),
        super(key: key, child: child);

  /// Creates the [Stream] to which to subscribe.
  final T Function() stream;

  /// Whether to wait until [value] is first read before creating and
  /// subscribing to the stream. When false, this happens as soon as the
  /// widget is mounted. Defaults to true.
  final bool lazy;

  /// Per-widget handle to the lazily created stream. Once the widget is
  /// mounted, it forwards to the value kept by the element.
  final _LazyValue<T> _value;

  /// The stream, created on first access.
  T get value => _value.value;

  @override
  bool updateShouldNotify(LazyInheritedStream<T> oldWidget) {
    return oldWidget.stream != stream;
  }

  @override
  InheritedElement createElement() => _LazyInheritedStreamElement<T>(this);
}

class _LazyInheritedStreamElement<T extends Stream<dynamic>>
    extends InheritedElement {
  _LazyInheritedStreamElement(LazyInheritedStream<T> widget) : super(widget) {
    _bind(widget._value);
  }

  /// The value that owns the created stream. It outlives individual widget
  /// instances; later widgets with the same [LazyInheritedStream.stream]
  /// forward to it.
  late _LazyValue<T> _state;

  StreamSubscription<dynamic>? _subscription;

  @override
  LazyInheritedStream<T> get widget => super.widget as LazyInheritedStream<T>;

  bool _dirty = false;

  void _bind(_LazyValue<T> state) {
    _state = state..onCreate = _subscribe;
    if (state.isCreated) _subscribe(state.value);
  }

  void _subscribe(T stream) {
    _subscription?.cancel();
    _subscription = stream.listen((dynamic _) => _handleUpdate());
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    if (!widget.lazy) _state.value;
  }

  @override
  void update(LazyInheritedStream<T> newWidget) {
    if (widget.stream != newWidget.stream) {
      _subscription?.cancel();
      _subscription = null;
      _state.onCreate = null;
      _bind(newWidget._value);
    } else if (!identical(newWidget._value, _state)) {
      newWidget._value.forwardTo(_state);
    }
    if (!newWidget.lazy) _state.value;
    super.update(newWidget);
  }

  @override
  Widget build() {
    if (_dirty) notifyClients(widget);
    return super.build();
  }

  void _handleUpdate() {
    _dirty = true;
    markNeedsBuild();
  }

  @override
  void notifyClients(LazyInheritedStream<T> oldWidget) {
    super.notifyClients(oldWidget);
    _dirty = false;
  }

  @override
  void unmount() {
    _state.onCreate = null;
    _subscription?.cancel();
    _subscription = null;
    super.unmount();
  }
}

class _LazyValue<T> {
  _LazyValue(this._create);

  final T Function() _create;

  _LazyValue<T>? _delegate;
  void Function(T value)? onCreate;
  bool _isCreated = false;
  late T _value;

  bool get isCreated => _delegate?.isCreated ?? _isCreated;

  void forwardTo(_LazyValue<T> other) => _delegate = other;

  T get value {
    final delegate = _delegate;
    if (delegate != null) return delegate.value;
    if (!_isCreated) {
      _value = _create();
      _isCreated = true;
      onCreate?.call(_value);
    }
    return _value;
  }
}
