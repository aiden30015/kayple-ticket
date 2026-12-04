import 'package:flutter/material.dart';

import '../api/models.dart';
import '../util/format.dart';
import 'common.dart';

/// 인기 티켓 카드 (가로 리스트).
class PopularCard extends StatelessWidget {
  const PopularCard({super.key, required this.ticket, required this.onTap});
  final TicketSummary ticket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: 130,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(children: [
              Poster(url: ticket.posterUrl, width: 130, height: 170),
              Positioned(
                left: 0,
                top: 0,
                child: Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: primary,
                    borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(8), bottomRight: Radius.circular(8)),
                  ),
                  child: Text('${ticket.rank ?? ''}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Text(ticket.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 2),
            Text(formatMinPrice(ticket.minPrice),
                style: TextStyle(fontSize: 12, color: primary, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// 전체 목록의 한 줄.
class TicketListTile extends StatelessWidget {
  const TicketListTile({super.key, required this.ticket, required this.onTap});
  final TicketSummary ticket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Poster(url: t.posterUrl, width: 76, height: 100),
            const SizedBox(width: 12),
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
                  const SizedBox(height: 4),
                  Text(t.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(t.venue, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  Text(t.nextShowAt == null ? '예정된 회차 없음' : '다음 공연 ${formatKst(t.nextShowAt)}',
                      style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  const SizedBox(height: 4),
                  Text(formatMinPrice(t.minPrice),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
