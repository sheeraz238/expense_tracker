import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connectivity_service.dart';

final connectivityServiceProvider = Provider<ConnectivityService>(
  (ref) => ConnectivityService(),
);

/// Emits the current connectivity state followed by subsequent changes.
final connectivityOnlineProvider = StreamProvider<bool>((ref) {
  final service = ref.watch(connectivityServiceProvider);
  return _watchConnectivity(service);
});

Stream<bool> _watchConnectivity(ConnectivityService service) async* {
  yield await service.isConnected;
  yield* service.onConnectivityChanged;
}
