import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../api/models.dart';
import '../auth/auth_scope.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import 'login_screen.dart';
import 'reservation_complete_screen.dart';

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.ticketId});
  final String ticketId;
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  TicketDetail? _ticket;
  Object? _error;
  bool _loading = true;

  // 로그인 화면을 다녀와도 이 State 는 유지되므로 선택값이 보존된다.
  String? _showId;
  int _quantity = 1;
  bool _submitting = false;

  // 같은 예약 시도(같은 회차/매수)는 같은 Idempotency-Key 를 재사용
  String? _idemKey;
  String? _idemSig;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final t = await AuthScope.api(context).getTicket(widget.ticketId);
      if (!mounted) return;
      setState(() {
        _ticket = t;
        _loading = false;
        // 새로고침 후에도 기존 선택 유지 (가능할 때만)
        final s = _selectedShow;
        if (s == null || s.remaining <= 0) {
          _showId = null;
          _quantity = 1;
        } else {
          _quantity = _quantity.clamp(1, _maxQty(s));
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Show? get _selectedShow {
    final t = _ticket;
    if (t == null || _showId == null) return null;
    for (final s in t.shows) {
      if (s.id == _showId) return s;
    }
    return null;
  }

  int _maxQty(Show s) {
    final m = _ticket?.maxPerOrder ?? 1;
    return s.remaining < m ? s.remaining : m;
  }

  bool get _onSale => _ticket?.status == 'ON_SALE';

  Future<void> _onReservePressed() async {
    final show = _selectedShow;
    if (show == null) {
      showSnack(context, '회차를 선택해 주세요.');
      return;
    }
    final auth = AuthScope.read(context);
    if (!auth.isLoggedIn) {
      final ok = await Navigator.of(context)
          .push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
      if (ok != true || !mounted) return;
      showSnack(context, '로그인되었습니다. 예약을 이어서 진행합니다.');
    }
    await _reserve();
  }

  Future<void> _reserve() async {
    final t = _ticket!;
    final show = _selectedShow;
    if (show == null || _submitting) return;
    final sig = '${show.id}:$_quantity';
    if (_idemSig != sig || _idemKey == null) {
      _idemKey = ApiClient.newIdempotencyKey();
      _idemSig = sig;
    }
    setState(() => _submitting = true);
    final nav = Navigator.of(context);
    try {
      final r = await AuthScope.api(context).createReservation(
        ticketId: t.id,
        showId: show.id,
        quantity: _quantity,
        idempotencyKey: _idemKey!,
      );
      _idemKey = null;
      if (!mounted) return;
      nav.pushReplacement(
          MaterialPageRoute(builder: (_) => ReservationCompleteScreen(reservation: r)));
    } on ApiException catch (e) {
      if (!mounted) return;
      // 처리 여부가 불확실한 오류(네트워크/5xx)만 같은 키 유지, 나머지는 새 시도
      if (!e.isTransient && e.code != 'IN_PROGRESS') _idemKey = null;
      showSnack(context, e.message);
      const reloadCodes = {'SOLD_OUT', 'NOT_ENOUGH_SEATS', 'NOT_ON_SALE_YET', 'SHOW_NOT_FOUND'};
      if (reloadCodes.contains(e.code)) {
        _load();
      } else if (e.status == 401) {
        // refresh 실패 → 로그아웃됨. 로그인 후 다시 이어가기
        final ok = await nav.push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
        if (ok == true && mounted) {
          setState(() => _submitting = false);
          await _reserve();
          return;
        }
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _ticket;
    return Scaffold(
      appBar: AppBar(title: const Text('티켓 상세')),
      body: t == null
          ? (_error != null ? ErrorView(error: _error!, onRetry: _load) : const LoadingView())
          : RefreshIndicator(onRefresh: _load, child: _buildBody(t)),
      bottomNavigationBar: t == null ? null : _buildBottom(t),
    );
  }

  Widget _buildBody(TicketDetail t) {
    final primary = Theme.of(context).colorScheme.primary;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Poster(url: t.posterUrl, width: 120, height: 160),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      StatusBadge(status: t.status),
                      const SizedBox(width: 6),
                      Text(t.categoryName,
                          style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ]),
                    const SizedBox(height: 6),
                    Text(t.title,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    _info('장소', t.venue),
                    _info('가격', formatMinPrice(t.minPrice)),
                    _info('1회 최대', '${t.maxPerOrder}매'),
                    if (t.status == 'COMING_SOON' && t.saleOpensAt != null)
                      _info('판매 오픈', formatKst(t.saleOpensAt)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(),
        _section('회차 선택'),
        if (t.shows.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('예약 가능한 회차가 없습니다.', style: TextStyle(color: Colors.black54)),
          ),
        for (final s in t.shows) _showTile(t, s, primary),
        if (_selectedShow != null && _onSale) ...[
          const SizedBox(height: 8),
          _section('매수 선택'),
          _quantityRow(_selectedShow!),
        ],
        const Divider(height: 32),
        _section('공연 소개'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(t.description, style: const TextStyle(height: 1.5)),
        ),
        const SizedBox(height: 16),
        _section('유의사항'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(t.notice, style: const TextStyle(height: 1.5, color: Colors.black54)),
        ),
      ],
    );
  }

  Widget _info(String label, String value) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '$label  ', style: const TextStyle(color: Colors.black45, fontSize: 13)),
          TextSpan(text: value, style: const TextStyle(fontSize: 13)),
        ])),
      );

  Widget _section(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      );

  Widget _showTile(TicketDetail t, Show s, Color primary) {
    final enabled = _onSale && s.remaining > 0 && !_submitting;
    final selected = s.id == _showId;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled
            ? () => setState(() {
                  _showId = s.id;
                  _quantity = _quantity.clamp(1, _maxQty(s));
                })
            : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: selected ? primary : const Color(0xFFDDDFE4), width: selected ? 1.5 : 1),
            color: enabled ? Colors.white : const Color(0xFFF6F7F9),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(formatKst(s.startsAt),
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: enabled ? Colors.black87 : Colors.black38)),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(formatPrice(s.price),
                      style: TextStyle(color: enabled ? Colors.black87 : Colors.black38)),
                  Text(s.remaining > 0 ? '잔여 ${s.remaining}석' : '매진',
                      style: TextStyle(
                          fontSize: 12, color: s.remaining > 0 ? primary : Colors.black38)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quantityRow(Show s) {
    final max = _maxQty(s);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Text('최대 $max매', style: const TextStyle(color: Colors.black54, fontSize: 13)),
          const Spacer(),
          IconButton.outlined(
            onPressed: _quantity > 1 && !_submitting ? () => setState(() => _quantity--) : null,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 44,
            child: Text('$_quantity',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          IconButton.outlined(
            onPressed: _quantity < max && !_submitting ? () => setState(() => _quantity++) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }

  Widget _buildBottom(TicketDetail t) {
    final s = _selectedShow;
    String label;
    VoidCallback? onPressed;
    if (t.status == 'SOLD_OUT') {
      label = '매진되었습니다';
    } else if (t.status == 'COMING_SOON') {
      label = t.saleOpensAt != null ? '${formatKst(t.saleOpensAt)} 오픈 예정' : '오픈 예정';
    } else if (s == null) {
      label = '회차를 선택해 주세요';
    } else {
      label = '예약하기';
      onPressed = _submitting ? null : _onReservePressed;
    }
    final total = s == null ? null : s.price * _quantity;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFEDEEF1))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (total != null && _onSale)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Text('총 결제 금액 ($_quantity매)',
                        style: const TextStyle(color: Colors.black54)),
                    const Spacer(),
                    Text(formatPrice(total),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            FilledButton(
              onPressed: onPressed,
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(label),
            ),
          ],
        ),
      ),
    );
  }
}
