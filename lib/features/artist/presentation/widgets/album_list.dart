import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_dimens.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_glass.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/providers/player_provider.dart';
import '../../../playlist_album_content/presentation/screens/playlist_album_content_screen.dart';

class AlbumListScreen extends StatelessWidget {
  final String title;
  final List<dynamic> albums;

  const AlbumListScreen({super.key, required this.title, required this.albums});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: ImmersiveTokens.page,
        cardColor: ImmersiveTokens.raisedSurface,
      ),
      child: Consumer<PlayerProvider>(
        builder: (context, playerProvider, child) {
          final hasPlayer =
              playerProvider.currentSong != null ||
              playerProvider.lastPlayedSong != null;

          return SafeArea(
            top: false,
            child: Scaffold(
              backgroundColor: ImmersiveTokens.page,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                title: Text(title, style: ImmersiveTokens.title),
                leading: Padding(
                  padding: const EdgeInsets.all(AppDimens.paddingSm),
                  child: ImmersiveGlass(
                    borderRadius: BorderRadius.circular(30),
                    child: IconButton(
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: ImmersiveTokens.textPrimary,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ),
              ),
              body: Stack(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      int crossAxisCount = 2;
                      if (width >= 1200) {
                        crossAxisCount = 5;
                      } else if (width >= 1000) {
                        crossAxisCount = 4;
                      } else if (width >= 700) {
                        crossAxisCount = 3;
                      }

                      final childAspectRatio = width >= 1000 ? 0.8 : 0.75;

                      return GridView.builder(
                        padding: EdgeInsets.only(
                          left: AppDimens.paddingLg,
                          right: AppDimens.paddingLg,
                          top: AppDimens.paddingLg,
                          bottom: hasPlayer
                              ? (AppDimens.miniPlayerHeightWide +
                                    AppDimens.spacingXxxl)
                              : AppDimens.paddingLg,
                        ),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          childAspectRatio: childAspectRatio,
                          crossAxisSpacing: AppDimens.spacingXxl,
                          mainAxisSpacing: AppDimens.spacingXxl,
                        ),
                        itemCount: albums.length,
                        itemBuilder: (context, index) => Container(
                          decoration: BoxDecoration(
                            color: ImmersiveTokens.raisedSurface,
                            borderRadius: BorderRadius.circular(
                              ImmersiveTokens.cardRadius,
                            ),
                            border: Border.all(
                              color: ImmersiveTokens.separator,
                            ),
                          ),
                          child: AlbumCard(album: albums[index]),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class AlbumCard extends StatelessWidget {
  final dynamic album;

  const AlbumCard({super.key, required this.album});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => PlaylistAlbumContent(content: album),
        ),
      ),
      child: Container(
        width: AppDimens.shimmerGridItem,
        decoration: BoxDecoration(
          color: ImmersiveTokens.raisedSurface,
          borderRadius: BorderRadius.circular(ImmersiveTokens.cardRadius),
          border: Border.all(color: ImmersiveTokens.separator),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(ImmersiveTokens.cardRadius),
              ),
              child: CachedNetworkImage(
                imageUrl: album.thumbnails.last.url,
                height: AppDimens.headerImageMd,
                width: AppDimens.shimmerGridItem,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  color: ImmersiveTokens.raisedSurface,
                  child: const Center(
                    child: Icon(
                      Icons.music_note,
                      color: ImmersiveTokens.textTertiary,
                    ),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  color: ImmersiveTokens.raisedSurface,
                  child: const Icon(
                    Icons.error,
                    color: ImmersiveTokens.textTertiary,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppDimens.paddingSm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.name,
                    style: ImmersiveTokens.bodyStrong,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    album.artist.name,
                    style: ImmersiveTokens.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
