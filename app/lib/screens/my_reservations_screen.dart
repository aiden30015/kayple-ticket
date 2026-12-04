import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/auth_scope.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import 'login_screen.dart';

class MyReservationsScreen extends StatefulWidget {
  const MyReservationsScreen({super.key});
  @override
  State<MyReservationsScreen> createState() => _MyReservationsScreenState();
}

class _MyReservationsScreenState extends State<MyReservationsScreen> {
  List<Reservation>? _items;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final r = await AuthScope.api(context).getMyReservations();
      if (mounted) setState(() => _items = r);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _login() async {
    final ok = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
    if (ok == true && mounted) {
      setState(() => _items = null);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    Widget body;
    if (!auth.isLoggedIn) {
      body = Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('로그인이 필요합니다.'),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _login, child: const Text('로그인')),
        ]),
      );
    } else if (_error != null && _items == null) {
      body = ErrorView(error: _error!, onRetry: _load);
    } else if (_items == null) {
      body = const LoadingView();
    } else if (_items!.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: const [
          SizedBox(height: 120),
          Center(child: Text('예약 내역이 없습니다.', style: TextStyle(color: Colors.black54))),
        ]),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView.separated(
          itemCount: _items!.length,
          separatorBuilder: (_, _) => const Divider(height: 1, indent: 16, endIndent: 16),
          itemBuilder: (_, i) => _tile(_items![i]),
        ),
      );
    }
    return Scaffold(appBar: AppBar(title: const Text('내 예약')), body: body);
  }

  Widget _tile(Reservation r) {
    final confirmed = r.status == 'CONFIRMED';
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Poster(url: r.posterUrl, width: 60, height: 80),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(confirmed ? '예약 확정' : '예약 취소',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: confirmed ? primary : Colors.black38)),
                const SizedBox(height: 2),
                Text(r.ticketTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 2),
                Text(formatKst(r.showStartsAt),
                    style: const TextStyle(fontSize: 13, color: Colors.black54)),
                Text('${r.quantity}매 · ${formatPrice(r.totalPrice)}',
                    style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
