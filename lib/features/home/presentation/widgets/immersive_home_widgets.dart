import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/models/song_model.dart';
import '../../../../core/theme/app_theme.dart';

enum ImmersiveHomeFacet { all, music, podcasts, audiobooks }

class ImmersiveHomeCard {
  const ImmersiveHomeCard({
    required this.title,
    required this.imageUrl,
    this.subtitle = '',
    this.isArtist = false,
    this.isPlaying = false,
    this.icon,
    this.onTap,
    this.onLongPress,
  });

  final String title;
  final String imageUrl;
  final String subtitle;
  final bool isArtist;
  final bool isPlaying;
  final IconData? icon;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
}

class ImmersiveHomeFacets extends StatelessWidget {
  const ImmersiveHomeFacets({
    super.key,
    required this.selected,
    required this.labels,
    required this.onChanged,
  });

  final ImmersiveHomeFacet selected;
  final Map<ImmersiveHomeFacet, String> labels;
  final ValueChanged<ImmersiveHomeFacet> onChanged;

  static const _order = [
    ImmersiveHomeFacet.all,
    ImmersiveHomeFacet.music,
    ImmersiveHomeFacet.podcasts,
    ImmersiveHomeFacet.audiobooks,
  ];

  @override
  Widget build(BuildContext context) {
    final accent = _accentOf(context);

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: ImmersiveTokens.gutter),
        itemCount: _order.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final facet = _order[index];
          final isSelected = facet == selected;

          return Material(
            color: isSelected
                ? accent.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => onChanged(facet),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Semantics(
                  selected: isSelected,
                  button: true,
                  child: Text(
                    labels[facet] ?? facet.name,
                    style: ImmersiveTokens.subhead.copyWith(
                      color: isSelected
                          ? accent
                          : ImmersiveTokens.textSecondary,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ImmersiveHomeShortcutGrid extends StatelessWidget {
  const ImmersiveHomeShortcutGrid({
    super.key,
    required this.songs,
    required this.playingSongId,
    required this.onPlay,
    required this.onLongPress,
    this.title = '',
  });

  final List<SongInfo> songs;
  final String? playingSongId;
  final ValueChanged<SongInfo> onPlay;
  final ValueChanged<SongInfo> onLongPress;
  final String title;

  @override
  Widget build(BuildContext context) {
    if (songs.isEmpty) return const SizedBox.shrink();

    final cards = songs
        .map(
          (song) => ImmersiveHomeCard(
            title: song.name,
            imageUrl: _firstThumbnail(song.thumbnails),
            isPlaying: playingSongId == song.videoId,
            onTap: () => onPlay(song),
            onLongPress: () => onLongPress(song),
          ),
        )
        .toList();

    return ImmersiveHomeCardGrid(title: title, cards: cards);
  }
}

class ImmersiveHomeCardGrid extends StatelessWidget {
  const ImmersiveHomeCardGrid({
    super.key,
    required this.cards,
    this.title = '',
  });

  final List<ImmersiveHomeCard> cards;
  final String title;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();

    final accent = _accentOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              ImmersiveTokens.gutter,
              16,
              ImmersiveTokens.gutter,
              8,
            ),
            child: Text(title, style: ImmersiveTokens.title),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 4
                : constraints.maxWidth >= 600
                ? 3
                : 2;

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(
                horizontal: ImmersiveTokens.gutter,
              ),
              itemCount: cards.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                mainAxisExtent: 64,
              ),
              itemBuilder: (context, index) {
                final card = cards[index];
                return Semantics(
                  button: true,
                  label: card.title,
                  child: GestureDetector(
                    onTap: card.onTap,
                    onLongPress: card.onLongPress,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        ImmersiveTokens.coverSmallRadius,
                      ),
                      child: ColoredBox(
                        color: Colors.white.withValues(alpha: 0.08),
                        child: Row(
                          children: [
                            if (card.icon != null)
                              Container(
                                width: 64,
                                height: 64,
                                color: accent.withValues(alpha: 0.2),
                                child: Icon(card.icon, color: accent, size: 26),
                              )
                            else
                              _Artwork(
                                url: card.imageUrl,
                                size: 64,
                                borderRadius: BorderRadius.circular(
                                  ImmersiveTokens.coverSmallRadius,
                                ),
                              ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: 6,
                                ),
                                child: Text(
                                  card.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: ImmersiveTokens.caption.copyWith(
                                    color: card.isPlaying
                                        ? accent
                                        : ImmersiveTokens.textPrimary,
                                    fontSize: 13,
                                    fontWeight: card.isPlaying
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class ImmersiveHomeMixGrid extends StatelessWidget {
  const ImmersiveHomeMixGrid({super.key, required this.cards, this.title = ''});

  final List<ImmersiveHomeCard> cards;
  final String title;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();
    final accent = _accentOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              ImmersiveTokens.gutter,
              16,
              ImmersiveTokens.gutter,
              8,
            ),
            child: Text(title, style: ImmersiveTokens.title),
          ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(
            horizontal: ImmersiveTokens.gutter,
          ),
          itemCount: cards.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 14,
            mainAxisExtent: 146,
          ),
          itemBuilder: (context, index) {
            final card = cards[index];
            return Semantics(
              button: true,
              label: '${card.title}, ${card.subtitle}',
              child: GestureDetector(
                onTap: card.onTap,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(
                          ImmersiveTokens.coverMediumRadius,
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _Artwork(
                              url: card.imageUrl,
                              size: double.infinity,
                              borderRadius: BorderRadius.circular(
                                ImmersiveTokens.coverMediumRadius,
                              ),
                            ),
                            if (card.icon != null)
                              ColoredBox(
                                color: accent.withValues(alpha: 0.18),
                                child: Icon(card.icon, color: accent, size: 30),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      card.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ImmersiveTokens.body.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (card.subtitle.isNotEmpty)
                      Text(
                        card.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ImmersiveTokens.caption,
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class ImmersiveHeroCarousel extends StatefulWidget {
  const ImmersiveHeroCarousel({
    super.key,
    required this.cards,
    this.height = 220,
  });

  final List<ImmersiveHomeCard> cards;
  final double height;

  @override
  State<ImmersiveHeroCarousel> createState() => _ImmersiveHeroCarouselState();
}

class _ImmersiveHeroCarouselState extends State<ImmersiveHeroCarousel> {
  final PageController _controller = PageController(viewportFraction: 0.86);
  int _current = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    if (cards.isEmpty) return const SizedBox.shrink();

    final current = _current.clamp(0, cards.length - 1);

    return Column(
      children: [
        SizedBox(
          height: widget.height,
          child: PageView.builder(
            controller: _controller,
            itemCount: cards.length,
            onPageChanged: (index) => setState(() => _current = index),
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _HeroCard(card: cards[index]),
            ),
          ),
        ),
        if (cards.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(cards.length, (index) {
                final active = index == current;
                return AnimatedContainer(
                  duration: ImmersiveTokens.mediumDuration,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: active
                        ? _accentOf(context)
                        : ImmersiveTokens.textTertiary,
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }
}

class ImmersiveHomeShelf extends StatelessWidget {
  const ImmersiveHomeShelf({
    super.key,
    required this.title,
    required this.cards,
    this.subtitle = '',
    this.circularArtwork = false,
  });

  final String title;
  final List<ImmersiveHomeCard> cards;
  final String subtitle;
  final bool circularArtwork;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            ImmersiveTokens.gutter,
            20,
            ImmersiveTokens.gutter,
            8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: ImmersiveTokens.title),
              if (subtitle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle, style: ImmersiveTokens.subhead),
                ),
            ],
          ),
        ),
        SizedBox(
          height: circularArtwork ? 168 : 180,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(
              horizontal: ImmersiveTokens.gutter,
            ),
            itemCount: cards.length,
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: _ShelfCard(
                card: cards[index],
                circularArtwork: circularArtwork,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

enum ImmersiveHomeStateType { loading, empty, error }

class ImmersiveHomeStateView extends StatelessWidget {
  const ImmersiveHomeStateView({
    super.key,
    required this.type,
    required this.message,
    this.onRetry,
  });

  final ImmersiveHomeStateType type;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final accent = _accentOf(context);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        ImmersiveTokens.gutter,
        24,
        ImmersiveTokens.gutter,
        8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (type == ImmersiveHomeStateType.loading)
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2, color: accent),
            )
          else
            Icon(
              type == ImmersiveHomeStateType.error
                  ? Icons.wifi_off_rounded
                  : Icons.music_note_rounded,
              color: accent,
              size: 28,
            ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: ImmersiveTokens.subhead,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: onRetry,
              child: Text('Retry', style: TextStyle(color: accent)),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.card});

  final ImmersiveHomeCard card;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: card.onTap,
      onLongPress: card.onLongPress,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ImmersiveTokens.cardRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Artwork(
              url: card.imageUrl,
              size: double.infinity,
              borderRadius: BorderRadius.circular(ImmersiveTokens.cardRadius),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xD9000000)],
                  stops: [0.3, 1],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (card.subtitle.isNotEmpty)
                    Text(
                      card.subtitle.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ImmersiveTokens.caption.copyWith(
                        color: ImmersiveTokens.textSecondary,
                        letterSpacing: 1.2,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    card.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ImmersiveTokens.headline,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShelfCard extends StatelessWidget {
  const _ShelfCard({required this.card, required this.circularArtwork});

  final ImmersiveHomeCard card;
  final bool circularArtwork;

  @override
  Widget build(BuildContext context) {
    final accent = _accentOf(context);
    final size = circularArtwork ? 112.0 : 120.0;

    return SizedBox(
      width: circularArtwork ? 120 : 140,
      child: GestureDetector(
        onTap: card.onTap,
        onLongPress: card.onLongPress,
        child: Semantics(
          button: true,
          label: card.title,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Artwork(
                url: card.imageUrl,
                size: size,
                shape: circularArtwork ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: circularArtwork
                    ? null
                    : BorderRadius.circular(ImmersiveTokens.coverMediumRadius),
              ),
              const SizedBox(height: 8),
              Text(
                card.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ImmersiveTokens.body.copyWith(
                  fontSize: 13,
                  color: card.isPlaying ? accent : ImmersiveTokens.textPrimary,
                  fontWeight: card.isPlaying
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
              if (card.subtitle.isNotEmpty)
                Text(
                  card.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ImmersiveTokens.caption,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({
    required this.url,
    required this.size,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
  });

  final String url;
  final double size;
  final BorderRadius? borderRadius;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    final image = url.trim().isEmpty
        ? Image.asset(
            'assets/app_icon.png',
            width: size,
            height: size,
            fit: BoxFit.cover,
          )
        : CachedNetworkImage(
            imageUrl: url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            placeholder: (context, url) => Image.asset(
              'assets/app_icon.png',
              width: size,
              height: size,
              fit: BoxFit.cover,
            ),
            errorWidget: (context, url, error) => Container(
              width: size,
              height: size,
              color: ImmersiveTokens.raisedSurface,
              child: Icon(
                Icons.music_note_rounded,
                color: ImmersiveTokens.textTertiary,
              ),
            ),
          );

    return Container(
      width: size == double.infinity ? null : size,
      height: size == double.infinity ? double.infinity : size,
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: shape == BoxShape.rectangle ? borderRadius : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox.expand(child: image),
    );
  }
}

Color _accentOf(BuildContext context) =>
    Theme.of(context).extension<MusiXAccent>()?.color ?? ImmersiveTokens.accent;

String _firstThumbnail(List<Thumbnail> thumbnails) =>
    thumbnails.isEmpty ? '' : thumbnails.last.url;
