import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/home_repository.dart';
import '../data/layanan.dart';
import '../data/outlet_info.dart';
import '../data/status_beranda.dart';

final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  return HomeRepository(ref.watch(apiClientProvider));
});

final layananProvider = FutureProvider<List<Layanan>>((ref) {
  ref.watch(customerSessionRevisionProvider);
  return ref.watch(homeRepositoryProvider).layanan();
});

final outletProvider = FutureProvider<OutletInfo>((ref) {
  ref.watch(customerSessionRevisionProvider);
  return ref.watch(homeRepositoryProvider).outlet();
});

final statusBerandaProvider = FutureProvider<StatusBeranda>((ref) {
  ref.watch(customerSessionRevisionProvider);
  return ref.watch(homeRepositoryProvider).statusBeranda();
});
