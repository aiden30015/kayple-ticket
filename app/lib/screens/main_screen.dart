import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/auth_scope.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import '../widgets/ticket_tiles.dart';
import 'detail_screen.dart';
import 'login_screen.dart';
import 'my_reservations_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  List<TicketSummary>? _popular;
  Object? _popularError;

  String _category = '';
  final List<TicketSummary> _items = [];
  String? _cursor;
  bool _hasMore = true;
  bool _loadingList = false;
  Object? _listError;
  int _listGen = 0; // 카테고리 전환 시 이전 응답 무시용

  @override
  void initState() {
    super.initState();
    _loadPopular();
    _reloadList();
  }

  Future<void> _loadPopular() async {
    setState(() => _popularError = null);
    try {
      final p = await AuthScope.api(context).getPopular();
      if (mounted) setState(() => _popular = p);
    } catch (e) {
      if (mounted) setState(() => _popularError = e);
    }
  }

  Future<void> _reloadList() async {
    _listGen++;
    setState(() {
      _items.clear();
      _cursor = null;
      _hasMore = true;
      _loadingList = false;
      _listError = null;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loadingList || !_hasMore) return;
    final gen = _listGen;
    setState(() {
      _loadingList = true;
      _listError = null;
    });
    try {
      final page = await AuthScope.api(context)
          .getTickets(category: _category, cursor: _cursor, limit: 10);
      if (!mounted || gen != _listGen) return;
      setState(() {
        _items.addAll(page.items);
        _cursor = page.nextCursor;
        _hasMore = page.nextCursor != null;
      });
    } catch (e) {
      if (mounted && gen == _listGen) setState(() => _listError = e);
    } finally {
      if (mounted && gen == _listGen) setState(() => _loadingList = false);
    }
  }

  Future<void> _refresh() => Future.wait([_loadPopular(), _reloadList()]);

  void _openDetail(TicketSummary t) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailScreen(ticketId: t.id)));
  }

  Future<void> _openMy() async {
    final auth = AuthScope.read(context);
    final nav = Navigator.of(context);
    if (!auth.isLoggedIn) {
      final ok = await nav.push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
      if (ok != true) return;
    }
    nav.push(MaterialPageRoute(builder: (_) => const MyReservationsScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('티켓 예약', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          TextButton(onPressed: _openMy, child: const Text('내 예약')),
          if (auth.isLoggedIn)
            TextButton(
              onPressed: () async {
                await auth.logout();
                if (context.mounted) showSnack(context, '로그아웃되었습니다.');
              },
              child: const Text('로그아웃'),
            )
          else
            TextButton(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const LoginScreen())),
              child: const Text('로그인'),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.pixels > n.metrics.maxScrollExtent - 300 && _listError == null) {
              _loadMore();
            }
            return false;
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              const SliverToBoxAdapter(child: _SectionTitle('인기 티켓')),
              SliverToBoxAdapter(child: _buildPopular()),
              const SliverToBoxAdapter(child: _SectionTitle('전체 티켓')),
              SliverToBoxAdapter(child: _buildChips()),
              SliverList.separated(
                itemCount: _items.length,
                itemBuilder: (_, i) =>
                    TicketListTile(ticket: _items[i], onTap: () => _openDetail(_items[i])),
                separatorBuilder: (_, _) => const Divider(height: 1, indent: 16, endIndent: 16),
              ),
              SliverToBoxAdapter(child: _buildListFooter()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPopular() {
    if (_popularError != null) {
      return SizedBox(height: 230, child: ErrorView(error: _popularError!, onRetry: _loadPopular));
    }
    final p = _popular;
    if (p == null) return const SizedBox(height: 230, child: LoadingView());
    return SizedBox(
      height: 240,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: p.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) => PopularCard(ticket: p[i], onTap: () => _openDetail(p[i])),
      ),
    );
  }

  Widget _buildChips() {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          for (final (code, label) in categories)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(label),
                selected: _category == code,
                showCheckmark: false,
                onSelected: (_) {
                  if (_category == code) return;
                  _category = code;
                  _reloadList();
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildListFooter() {
    if (_listError != null) {
      return ErrorView(error: _listError!, onRetry: _loadMore);
    }
    if (_loadingList) return const LoadingView();
    if (_items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: Text('티켓이 없습니다.', style: TextStyle(color: Colors.black54))),
      );
    }
    if (_hasMore) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: OutlinedButton(onPressed: _loadMore, child: const Text('더 보기')),
      );
    }
    return const SizedBox(height: 24);
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      );
}
