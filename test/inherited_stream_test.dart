// ignore_for_file: prefer_const_constructors
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inherited_stream/inherited_stream.dart';

class InheritedIntStream extends InheritedStream<Stream<int>> {
  const InheritedIntStream({
    required Stream<int> stream,
    required Widget child,
    Key? key,
  }) : super(key: key, stream: stream, child: child);
}

class DeferredInheritedIntStream extends DeferredInheritedStream<Stream<int>> {
  const DeferredInheritedIntStream({
    required Future<Stream<int>> deferredStream,
    required Widget child,
    Key? key,
  }) : super(key: key, deferredStream: deferredStream, child: child);
}

class LazyInheritedIntStream extends LazyInheritedStream<Stream<int>> {
  LazyInheritedIntStream({
    required Stream<int> Function() stream,
    required Widget child,
    bool lazy = true,
    Key? key,
  }) : super(key: key, stream: stream, child: child, lazy: lazy);
}

class StateStream<S> extends Stream<S> {
  StateStream(this._state);

  final _controller = StreamController<S>.broadcast();

  S _state;
  S get state => _state;

  int listenCount = 0;

  bool get hasListener => _controller.hasListener;

  void emit(S value) {
    _state = value;
    _controller.add(value);
  }

  @override
  StreamSubscription<S> listen(
    void Function(S event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    listenCount++;
    return _controller.stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }
}

typedef Counter = StateStream<int>;
typedef Profile = StateStream<ProfileState>;

@immutable
class ProfileState {
  const ProfileState({required this.count, required this.name});

  final int count;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is ProfileState && other.count == count && other.name == name;

  @override
  int get hashCode => Object.hash(count, name);
}

extension on WidgetTester {
  Future<void> emitAndSettle<S>(StateStream<S> stream, S value) async {
    stream.emit(value);
    await pumpAndSettle();
  }
}

void main() {
  group('InheritedStream', () {
    testWidgets('does not rebuild unnecessarily', (tester) async {
      var buildCount = 0;
      final controller = StreamController<int>();
      final Widget builder = Builder(
        builder: (context) {
          context.dependOnInheritedWidgetOfExactType<InheritedIntStream>();
          buildCount += 1;
          return Container();
        },
      );
      final Widget inner = InheritedIntStream(
        stream: controller.stream,
        child: builder,
      );

      await tester.pumpWidget(inner);
      expect(buildCount, equals(1));

      await tester.pumpWidget(inner);
      expect(buildCount, equals(1));

      await tester.pump();
      expect(buildCount, equals(1));
    });

    testWidgets('updates dependents when stream emits', (tester) async {
      var buildCount = 0;
      final controller = StreamController<int>();
      final Widget builder = Builder(
        builder: (context) {
          context.dependOnInheritedWidgetOfExactType<InheritedIntStream>();
          buildCount += 1;
          return Container();
        },
      );
      final Widget inner = InheritedIntStream(
        stream: controller.stream,
        child: builder,
      );

      await tester.pumpWidget(inner);
      expect(buildCount, equals(1));

      controller.add(1);
      await tester.pumpAndSettle();

      expect(buildCount, equals(2));

      await tester.pumpWidget(inner);
      expect(buildCount, equals(2));
    });

    testWidgets('updates dependents when stream changes', (tester) async {
      var buildCount = 0;
      final controller = StreamController<int>();
      final Widget builder = Builder(
        builder: (context) {
          context.dependOnInheritedWidgetOfExactType<InheritedIntStream>();
          buildCount += 1;
          return Container();
        },
      );
      final Widget inner = InheritedIntStream(
        stream: controller.stream,
        child: builder,
      );

      await tester.pumpWidget(inner);
      expect(buildCount, equals(1));

      await tester.pumpWidget(
        InheritedIntStream(
          stream: const Stream<int>.empty(),
          child: builder,
        ),
      );
      expect(buildCount, equals(2));
    });
  });

  group('DeferredInheritedStream', () {
    testWidgets('does not rebuild unnecessarily', (tester) async {
      var buildCount = 0;
      final completer = Completer<Stream<int>>();
      final Widget builder = Builder(
        builder: (context) {
          context
              .dependOnInheritedWidgetOfExactType<DeferredInheritedIntStream>();
          buildCount += 1;
          return Container();
        },
      );
      final Widget inner = DeferredInheritedIntStream(
        deferredStream: completer.future,
        child: builder,
      );

      await tester.pumpWidget(inner);
      expect(buildCount, equals(1));

      await tester.pumpWidget(inner);
      expect(buildCount, equals(1));

      await tester.pump();
      expect(buildCount, equals(1));
    });

    testWidgets('updates dependents when deferred stream emits',
        (tester) async {
      var buildCount = 0;
      final controller = StreamController<int>();
      final completer = Completer<Stream<int>>();
      final Widget builder = Builder(
        builder: (context) {
          context
              .dependOnInheritedWidgetOfExactType<DeferredInheritedIntStream>();
          buildCount += 1;
          return Container();
        },
      );
      final Widget inner = DeferredInheritedIntStream(
        deferredStream: completer.future,
        child: builder,
      );

      await tester.pumpWidget(inner);
      expect(buildCount, equals(1));

      controller.add(1);
      await tester.pumpAndSettle();

      expect(buildCount, equals(1));

      completer.complete(controller.stream);

      await tester.pumpWidget(inner);
      expect(buildCount, equals(2));

      await tester.pumpWidget(inner);
      expect(buildCount, equals(2));
    });

    testWidgets('updates dependents when deferred stream changes',
        (tester) async {
      var buildCount = 0;
      final completer = Completer<Stream<int>>();
      final Widget builder = Builder(
        builder: (context) {
          context
              .dependOnInheritedWidgetOfExactType<DeferredInheritedIntStream>();
          buildCount += 1;
          return Container();
        },
      );
      final Widget inner = DeferredInheritedIntStream(
        deferredStream: completer.future,
        child: builder,
      );

      await tester.pumpWidget(inner);
      expect(buildCount, equals(1));

      await tester.pumpWidget(
        DeferredInheritedIntStream(
          deferredStream: Future.value(Stream.value(0)),
          child: builder,
        ),
      );
      expect(buildCount, equals(2));
    });
  });

  group('LazyInheritedStream', () {
    testWidgets('does not create the stream until value is read',
        (tester) async {
      var createCount = 0;
      final controller = StreamController<int>.broadcast();
      Stream<int> create() {
        createCount += 1;
        return controller.stream;
      }

      await tester.pumpWidget(
        LazyInheritedIntStream(stream: create, child: const SizedBox()),
      );
      expect(createCount, equals(0));

      await tester.pumpWidget(
        LazyInheritedIntStream(
          stream: create,
          child: Builder(
            builder: (context) {
              context
                  .dependOnInheritedWidgetOfExactType<LazyInheritedIntStream>()!
                  .value;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(createCount, equals(1));
    });

    testWidgets('creates the stream on mount when lazy is false',
        (tester) async {
      var createCount = 0;
      final controller = StreamController<int>.broadcast();

      final widget = LazyInheritedIntStream(
        stream: () {
          createCount += 1;
          return controller.stream;
        },
        lazy: false,
        child: const SizedBox(),
      );
      expect(createCount, equals(0));

      await tester.pumpWidget(widget);
      expect(createCount, equals(1));
      expect(controller.hasListener, isTrue);
    });

    testWidgets('caches the created value', (tester) async {
      var createCount = 0;
      final widget = LazyInheritedIntStream(
        stream: () {
          createCount += 1;
          return const Stream<int>.empty();
        },
        child: const SizedBox(),
      );

      expect(widget.value, same(widget.value));
      expect(createCount, equals(1));
    });

    testWidgets('does not rebuild unnecessarily', (tester) async {
      var buildCount = 0;
      final create = () => const Stream<int>.empty();
      final Widget builder = Builder(
        builder: (context) {
          context.dependOnInheritedWidgetOfExactType<LazyInheritedIntStream>();
          buildCount += 1;
          return const SizedBox();
        },
      );

      await tester.pumpWidget(
        LazyInheritedIntStream(stream: create, child: builder),
      );
      await tester.pumpWidget(
        LazyInheritedIntStream(stream: create, child: builder),
      );

      expect(buildCount, equals(1));
    });

    testWidgets('updates dependents when the stream emits', (tester) async {
      var buildCount = 0;
      final controller = StreamController<int>.broadcast();
      Stream<int> create() => controller.stream;

      await tester.pumpWidget(
        LazyInheritedIntStream(
          stream: create,
          child: Builder(
            builder: (context) {
              context
                  .dependOnInheritedWidgetOfExactType<LazyInheritedIntStream>()!
                  .value;
              buildCount += 1;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(buildCount, equals(1));

      controller.add(1);
      await tester.pumpAndSettle();
      expect(buildCount, equals(2));
    });

    testWidgets('keeps the same stream when the parent rebuilds',
        (tester) async {
      var createCount = 0;
      final create = () {
        createCount += 1;
        return const Stream<int>.empty();
      };

      Widget build() => LazyInheritedIntStream(
            stream: create,
            lazy: false,
            child: const SizedBox(),
          );

      await tester.pumpWidget(build());
      await tester.pumpWidget(build());

      expect(createCount, equals(1));
    });
  });

  group('context.read', () {
    testWidgets('returns the nearest stream', (tester) async {
      final counter = Counter(0);
      Counter? result;

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: counter,
          child: Builder(
            builder: (context) {
              result = context.read<Counter>();
              return const SizedBox();
            },
          ),
        ),
      );

      expect(result, same(counter));
    });

    testWidgets('can be called outside of build', (tester) async {
      final counter = Counter(0);
      late BuildContext capturedContext;

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: counter,
          child: Builder(
            builder: (context) {
              capturedContext = context;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(capturedContext.read<Counter>(), same(counter));
    });

    testWidgets('does not rebuild when the stream emits', (tester) async {
      var buildCount = 0;
      final counter = Counter(0);

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: counter,
          child: Builder(
            builder: (context) {
              context.read<Counter>();
              buildCount += 1;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(buildCount, equals(1));

      await tester.emitAndSettle(counter, 1);
      expect(buildCount, equals(1));
    });

    testWidgets('does not rebuild when the stream changes', (tester) async {
      var buildCount = 0;
      final Widget builder = Builder(
        builder: (context) {
          context.read<Counter>();
          buildCount += 1;
          return const SizedBox();
        },
      );

      await tester.pumpWidget(
        InheritedStream<Counter>(stream: Counter(0), child: builder),
      );
      await tester.pumpWidget(
        InheritedStream<Counter>(stream: Counter(0), child: builder),
      );

      expect(buildCount, equals(1));
    });

    testWidgets('returns the nearest ancestor when nested', (tester) async {
      final outer = Counter(0);
      final inner = Counter(0);
      Counter? result;

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: outer,
          child: InheritedStream<Counter>(
            stream: inner,
            child: Builder(
              builder: (context) {
                result = context.read<Counter>();
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      expect(result, same(inner));
    });

    testWidgets('finds each type independently', (tester) async {
      final counter = Counter(0);
      final profile = Profile(ProfileState(count: 0, name: 'a'));
      Counter? counterResult;
      Profile? profileResult;

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: counter,
          child: InheritedStream<Profile>(
            stream: profile,
            child: Builder(
              builder: (context) {
                counterResult = context.read<Counter>();
                profileResult = context.read<Profile>();
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      expect(counterResult, same(counter));
      expect(profileResult, same(profile));
    });

    testWidgets('throws a FlutterError when there is no ancestor',
        (tester) async {
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            context.read<Counter>();
            return const SizedBox();
          },
        ),
      );

      expect(
        tester.takeException(),
        isA<FlutterError>().having(
          (e) => e.message,
          'message',
          contains('No InheritedStream<StateStream<int>> found'),
        ),
      );
    });

    testWidgets('does not find subclasses of InheritedStream', (tester) async {
      await tester.pumpWidget(
        InheritedIntStream(
          stream: const Stream<int>.empty(),
          child: Builder(
            builder: (context) {
              context.read<Stream<int>>();
              return const SizedBox();
            },
          ),
        ),
      );

      expect(tester.takeException(), isA<FlutterError>());
    });

    testWidgets('requires the type argument to match exactly', (tester) async {
      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: Counter(0),
          child: Builder(
            builder: (context) {
              context.read<Stream<int>>();
              return const SizedBox();
            },
          ),
        ),
      );

      expect(tester.takeException(), isA<FlutterError>());
    });
  });

  group('context.watch', () {
    testWidgets('returns the nearest stream', (tester) async {
      final counter = Counter(0);
      Counter? result;

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: counter,
          child: Builder(
            builder: (context) {
              result = context.watch<Counter>();
              return const SizedBox();
            },
          ),
        ),
      );

      expect(result, same(counter));
    });

    testWidgets('rebuilds on every emission', (tester) async {
      final states = <int>[];
      final counter = Counter(0);

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: counter,
          child: Builder(
            builder: (context) {
              states.add(context.watch<Counter>().state);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(states, equals([0]));

      await tester.emitAndSettle(counter, 1);
      await tester.emitAndSettle(counter, 2);
      await tester.emitAndSettle(counter, 2);

      expect(states, equals([0, 1, 2, 2]));
    });

    testWidgets('rebuilds with the new stream when the stream changes',
        (tester) async {
      final first = Counter(0);
      final second = Counter(10);
      final results = <Counter>[];
      final Widget builder = Builder(
        builder: (context) {
          results.add(context.watch<Counter>());
          return const SizedBox();
        },
      );

      await tester.pumpWidget(
        InheritedStream<Counter>(stream: first, child: builder),
      );
      await tester.pumpWidget(
        InheritedStream<Counter>(stream: second, child: builder),
      );

      expect(results, equals([first, second]));
    });

    testWidgets('only listens to the nearest ancestor', (tester) async {
      var buildCount = 0;
      final outer = Counter(0);
      final inner = Counter(0);

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: outer,
          child: InheritedStream<Counter>(
            stream: inner,
            child: Builder(
              builder: (context) {
                context.watch<Counter>();
                buildCount += 1;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(buildCount, equals(1));

      await tester.emitAndSettle(outer, 1);
      expect(buildCount, equals(1));

      await tester.emitAndSettle(inner, 1);
      expect(buildCount, equals(2));
    });

    testWidgets('only rebuilds dependents of the emitting type',
        (tester) async {
      var counterBuilds = 0;
      var profileBuilds = 0;
      final counter = Counter(0);
      final profile = Profile(ProfileState(count: 0, name: 'a'));

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: counter,
          child: InheritedStream<Profile>(
            stream: profile,
            child: Column(
              children: [
                Builder(
                  builder: (context) {
                    context.watch<Counter>();
                    counterBuilds += 1;
                    return const SizedBox();
                  },
                ),
                Builder(
                  builder: (context) {
                    context.watch<Profile>();
                    profileBuilds += 1;
                    return const SizedBox();
                  },
                ),
              ],
            ),
          ),
        ),
      );
      expect([counterBuilds, profileBuilds], equals([1, 1]));

      await tester.emitAndSettle(counter, 1);
      expect([counterBuilds, profileBuilds], equals([2, 1]));

      await tester.emitAndSettle(profile, ProfileState(count: 0, name: 'b'));
      expect([counterBuilds, profileBuilds], equals([2, 2]));
    });

    testWidgets('throws a FlutterError when there is no ancestor',
        (tester) async {
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            context.watch<Counter>();
            return const SizedBox();
          },
        ),
      );

      expect(tester.takeException(), isA<FlutterError>());
    });
  });

  group('context.select', () {
    testWidgets('returns the selected value', (tester) async {
      bool? isEven;

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: Counter(3),
          child: Builder(
            builder: (context) {
              isEven = context.select((Counter c) => c.state.isEven);
              return const SizedBox();
            },
          ),
        ),
      );

      expect(isEven, isFalse);
    });

    testWidgets('rebuilds only when the selected value changes',
        (tester) async {
      final values = <bool>[];
      final counter = Counter(0);

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: counter,
          child: Builder(
            builder: (context) {
              values.add(context.select((Counter c) => c.state.isEven));
              return const SizedBox();
            },
          ),
        ),
      );
      expect(values, equals([true]));

      await tester.emitAndSettle(counter, 2);
      expect(values, equals([true]));

      await tester.emitAndSettle(counter, 3);
      expect(values, equals([true, false]));

      await tester.emitAndSettle(counter, 5);
      expect(values, equals([true, false]));
    });

    testWidgets('rebuilds when any of several selectors changes',
        (tester) async {
      var buildCount = 0;
      final profile = Profile(ProfileState(count: 0, name: 'a'));

      await tester.pumpWidget(
        InheritedStream<Profile>(
          stream: profile,
          child: Builder(
            builder: (context) {
              context
                ..select((Profile p) => p.state.count)
                ..select((Profile p) => p.state.name);
              buildCount += 1;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(buildCount, equals(1));

      await tester.emitAndSettle(profile, ProfileState(count: 0, name: 'a'));
      expect(buildCount, equals(1));

      await tester.emitAndSettle(profile, ProfileState(count: 0, name: 'b'));
      expect(buildCount, equals(2));

      await tester.emitAndSettle(profile, ProfileState(count: 1, name: 'b'));
      expect(buildCount, equals(3));
    });

    testWidgets('rebuilds on every emission when combined with watch',
        (tester) async {
      var buildCount = 0;
      final counter = Counter(0);

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: counter,
          child: Builder(
            builder: (context) {
              context
                ..select((Counter c) => c.state.isEven)
                ..watch<Counter>();
              buildCount += 1;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(buildCount, equals(1));

      await tester.emitAndSettle(counter, 2);
      expect(buildCount, equals(2));
    });

    testWidgets('isolates dependents with different selectors', (tester) async {
      var countBuilds = 0;
      var nameBuilds = 0;
      final profile = Profile(ProfileState(count: 0, name: 'a'));

      await tester.pumpWidget(
        InheritedStream<Profile>(
          stream: profile,
          child: Column(
            children: [
              Builder(
                builder: (context) {
                  context.select((Profile p) => p.state.count);
                  countBuilds += 1;
                  return const SizedBox();
                },
              ),
              Builder(
                builder: (context) {
                  context.select((Profile p) => p.state.name);
                  nameBuilds += 1;
                  return const SizedBox();
                },
              ),
            ],
          ),
        ),
      );
      expect([countBuilds, nameBuilds], equals([1, 1]));

      await tester.emitAndSettle(profile, ProfileState(count: 1, name: 'a'));
      expect([countBuilds, nameBuilds], equals([2, 1]));

      await tester.emitAndSettle(profile, ProfileState(count: 1, name: 'b'));
      expect([countBuilds, nameBuilds], equals([2, 2]));
    });

    testWidgets('drops selectors that are no longer used after a rebuild',
        (tester) async {
      var buildCount = 0;
      var selectName = false;
      late StateSetter setState;
      final profile = Profile(ProfileState(count: 0, name: 'a'));

      await tester.pumpWidget(
        InheritedStream<Profile>(
          stream: profile,
          child: StatefulBuilder(
            builder: (context, setter) {
              setState = setter;
              if (selectName) {
                context.select((Profile p) => p.state.name);
              } else {
                context.select((Profile p) => p.state.count);
              }
              buildCount += 1;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(buildCount, equals(1));

      setState(() => selectName = true);
      await tester.pump();
      expect(buildCount, equals(2));

      await tester.emitAndSettle(profile, ProfileState(count: 1, name: 'a'));
      expect(buildCount, equals(2));

      await tester.emitAndSettle(profile, ProfileState(count: 1, name: 'b'));
      expect(buildCount, equals(3));
    });

    testWidgets('stops rebuilding on every emission after watch is dropped',
        (tester) async {
      var buildCount = 0;
      var useWatch = true;
      late StateSetter setState;
      final counter = Counter(0);

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: counter,
          child: StatefulBuilder(
            builder: (context, setter) {
              setState = setter;
              if (useWatch) {
                context.watch<Counter>();
              } else {
                context.select((Counter c) => c.state.isEven);
              }
              buildCount += 1;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(buildCount, equals(1));

      setState(() => useWatch = false);
      await tester.pump();
      expect(buildCount, equals(2));

      await tester.emitAndSettle(counter, 2);
      expect(buildCount, equals(2));

      await tester.emitAndSettle(counter, 3);
      expect(buildCount, equals(3));
    });

    testWidgets('does not accumulate selectors across rebuilds',
        (tester) async {
      var selectorCalls = 0;
      late StateSetter setState;
      final counter = Counter(0);

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: counter,
          child: StatefulBuilder(
            builder: (context, setter) {
              setState = setter;
              context.select((Counter c) {
                selectorCalls += 1;
                return c.state.isEven;
              });
              return const SizedBox();
            },
          ),
        ),
      );

      for (var i = 0; i < 3; i++) {
        setState(() {});
        await tester.pump();
      }

      selectorCalls = 0;
      await tester.emitAndSettle(counter, 2);

      expect(selectorCalls, equals(1));
    });

    testWidgets('re-evaluates selectors against a new stream', (tester) async {
      final values = <int>[];
      final Widget builder = Builder(
        builder: (context) {
          values.add(context.select((Counter c) => c.state));
          return const SizedBox();
        },
      );

      await tester.pumpWidget(
        InheritedStream<Counter>(stream: Counter(1), child: builder),
      );
      expect(values, equals([1]));

      await tester.pumpWidget(
        InheritedStream<Counter>(stream: Counter(1), child: builder),
      );
      expect(values, equals([1]));

      await tester.pumpWidget(
        InheritedStream<Counter>(stream: Counter(2), child: builder),
      );
      expect(values, equals([1, 2]));
    });

    testWidgets('compares selected values with ==', (tester) async {
      var buildCount = 0;
      final profile = Profile(ProfileState(count: 0, name: 'a'));

      await tester.pumpWidget(
        InheritedStream<Profile>(
          stream: profile,
          child: Builder(
            builder: (context) {
              context.select((Profile p) => p.state);
              buildCount += 1;
              return const SizedBox();
            },
          ),
        ),
      );

      await tester.emitAndSettle(profile, ProfileState(count: 0, name: 'a'));
      expect(buildCount, equals(1));
    });

    testWidgets('works inside a LayoutBuilder builder', (tester) async {
      final values = <bool>[];
      final counter = Counter(0);

      await tester.pumpWidget(
        InheritedStream<Counter>(
          stream: counter,
          child: LayoutBuilder(
            builder: (context, constraints) {
              values.add(context.select((Counter c) => c.state.isEven));
              return const SizedBox();
            },
          ),
        ),
      );
      expect(values, equals([true]));

      await tester.emitAndSettle(counter, 2);
      expect(values, equals([true]));

      await tester.emitAndSettle(counter, 3);
      expect(values, equals([true, false]));
    });

    testWidgets('throws a FlutterError when there is no ancestor',
        (tester) async {
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            context.select((Counter c) => c.state);
            return const SizedBox();
          },
        ),
      );

      expect(tester.takeException(), isA<FlutterError>());
    });
  });
}
