import 'package:flutter/material.dart';

import '../domain/favorite_destination.dart';
import '../domain/favorite_service.dart';
import 'favorite_providers.dart';
import 'favorite_screen_style.dart';

const _favoriteCardShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(16)),
  side: BorderSide(color: FavoriteScreenStyle.border),
);

class FavoriteCardsSliver extends StatelessWidget {
  const FavoriteCardsSliver({
    super.key,
    required this.items,
    required this.itemBuilder,
    this.feed,
    this.onLoadNext,
    this.emptyTitle = 'Belum ada nomor favorit.',
    this.emptyDescription,
  });

  final List<FavoriteDestination> items;
  final Widget Function(FavoriteDestination) itemBuilder;
  final FavoriteFeedState? feed;
  final VoidCallback? onLoadNext;
  final String emptyTitle;
  final String? emptyDescription;

  @override
  Widget build(BuildContext context) {
    return SliverList.builder(
      itemCount:
          items.length + (items.isEmpty || feed?.hasMore == true ? 1 : 0),
      itemBuilder: (context, index) {
        if (index < items.length) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: itemBuilder(items[index]),
          );
        }
        if (feed?.hasError == true) {
          return _FavoriteStatusCard(
            title: 'Favorit gagal dimuat.',
            action: TextButton(
              onPressed: onLoadNext,
              child: const Text('Coba Lagi'),
            ),
          );
        }
        if (feed?.hasMore == true) {
          if (feed?.isLoading == false) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) onLoadNext?.call();
            });
          }
          return const FavoriteLoadingCard();
        }
        return _FavoriteStatusCard(
          title: emptyTitle,
          description: emptyDescription,
        );
      },
    );
  }
}

class _FavoriteStatusCard extends StatelessWidget {
  const _FavoriteStatusCard({
    required this.title,
    this.description,
    this.action,
  });

  final String title;
  final String? description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: _favoriteCardShape,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          spacing: 6,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: FavoriteScreenStyle.text(16, weight: FontWeight.w600),
            ),
            if (description != null)
              Text(
                description!,
                textAlign: TextAlign.center,
                style: FavoriteScreenStyle.text(
                  14,
                  color: FavoriteScreenStyle.muted,
                ),
              ),
            ?action,
          ],
        ),
      ),
    );
  }
}

class FavoriteLoadingCard extends StatelessWidget {
  const FavoriteLoadingCard({super.key});

  @override
  Widget build(BuildContext context) {
    const placeholder = Color(0xFFF1F5F9);
    return Semantics(
      label: 'Memuat daftar favorit',
      child: Material(
        color: Colors.white,
        shape: _favoriteCardShape,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: placeholder,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              Expanded(
                child: Column(
                  spacing: 6,
                  children: [
                    for (final width in const [0.48, 0.33, 0.39])
                      FractionallySizedBox(
                        widthFactor: width,
                        alignment: AlignmentDirectional.centerStart,
                        child: Container(
                          height: 12,
                          decoration: BoxDecoration(
                            color: placeholder,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FavoriteDestinationCard extends StatelessWidget {
  const FavoriteDestinationCard({
    required this.favorite,
    super.key,
    this.onTap,
    this.trailing,
    this.service,
    this.providerLabel,
  });

  final FavoriteDestination favorite;
  final VoidCallback? onTap;
  final Widget? trailing;
  final FavoriteService? service;
  final String? providerLabel;

  @override
  Widget build(BuildContext context) {
    final service = favorite.service ?? this.service;
    final label =
        favorite.label ?? providerLabel ?? service?.label ?? 'Favorit';
    final provider =
        providerLabel ??
        service?.providers[favorite.providerCode] ??
        favorite.providerCode;
    final details = [service?.label, provider].nonNulls.join(' • ');
    final number = switch (service) {
      FavoriteService.pulsa ||
      FavoriteService.data ||
      FavoriteService.plnToken ||
      FavoriteService.plnBill => favorite.customerNumber.replaceFirstMapped(
        RegExp(r'^(\d{4})(\d{4})(\d{3,4})$'),
        (match) => '${match[1]}-${match[2]}-${match[3]}',
      ),
      _ => favorite.customerNumber,
    };
    final icon = switch (service) {
      FavoriteService.pulsa ||
      FavoriteService.data => Icons.smartphone_outlined,
      FavoriteService.plnToken ||
      FavoriteService.plnBill => Icons.bolt_outlined,
      FavoriteService.bpjs => Icons.health_and_safety_outlined,
      FavoriteService.pdam => Icons.water_drop_outlined,
      FavoriteService.ewallet => Icons.account_balance_wallet_outlined,
      FavoriteService.game => Icons.sports_esports_outlined,
      null => Icons.star_outline,
    };

    return Material(
      color: Colors.white,
      shape: _favoriteCardShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: FavoriteScreenStyle.primaryTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: FavoriteScreenStyle.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FavoriteScreenStyle.text(
                        16,
                        weight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      number,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FavoriteScreenStyle.number(
                        14,
                        color: FavoriteScreenStyle.muted,
                      ),
                    ),
                    if (details.isNotEmpty)
                      Text(
                        details,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FavoriteScreenStyle.text(
                          12,
                          weight: FontWeight.w500,
                          color: FavoriteScreenStyle.muted,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}
