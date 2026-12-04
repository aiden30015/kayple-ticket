import 'package:flutter/material.dart';

import '../api/models.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import 'my_reservations_screen.dart';

class ReservationCompleteScreen extends StatelessWidget {
  const ReservationCompleteScreen({super.key, required this.reservation});
  final Reservation reservation;

  @override
  Widget build(BuildContext context) {
    final r = reservation;
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(title: const Text('예약 완료'), automaticallyImplyLeading: false),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Icon(Icons.check_circle_outline, size: 64, color: primary),
          const SizedBox(height: 12),
          const Text('예약이 완료되었습니다',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFEDEEF1)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Poster(url: r.posterUrl, width: 72, height: 96),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.ticketTitle,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 6),
                      _row('예약번호', r.id),
                      _row('장소', r.venue),
                      _row('일시', formatKst(r.showStartsAt)),
                      _row('매수', '${r.quantity}매 (${formatPrice(r.unitPrice)})'),
                      _row('결제 금액', formatPrice(r.totalPrice)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: () {
              final nav = Navigator.of(context);
              nav.popUntil((route) => route.isFirst);
              nav.push(MaterialPageRoute(builder: (_) => const MyReservationsScreen()));
            },
            child: const Text('내 예약 보기'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
            child: const Text('홈으로'),
          ),
        ],
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 64,
              child: Text(k, style: const TextStyle(color: Colors.black45, fontSize: 13))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 13))),
        ]),
      );
}
