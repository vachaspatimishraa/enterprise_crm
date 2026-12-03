import 'package:material_ui/material_ui.dart';

/// Layout shape presets for [CrmSkeletonLoader].
enum CrmSkeletonVariant { list, table, grid }

/// Reusable animated skeleton placeholder replacing jarring spinners
/// during initial data fetches across enterprise workspaces.
class CrmSkeletonLoader extends StatefulWidget {
  final CrmSkeletonVariant variant;
  final int itemCount;
  final String? message;

  const CrmSkeletonLoader({
    super.key,
    this.variant = CrmSkeletonVariant.list,
    this.itemCount = 6,
    this.message,
  });

  @override
  State<CrmSkeletonLoader> createState() => _CrmSkeletonLoaderState();
}

class _CrmSkeletonLoaderState extends State<CrmSkeletonLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final alpha = 0.35 + (_controller.value * 0.35);
        final boneColor = colorScheme.surfaceContainerHighest.withValues(
          alpha: alpha,
        );

        Widget content;
        switch (widget.variant) {
          case CrmSkeletonVariant.table:
            content = _buildTableSkeleton(colorScheme, boneColor);
          case CrmSkeletonVariant.grid:
            content = _buildGridSkeleton(colorScheme, boneColor);
          case CrmSkeletonVariant.list:
            content = _buildListSkeleton(colorScheme, boneColor);
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.message != null) ...[
                Row(
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.message!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              content,
            ],
          ),
        );
      },
    );
  }

  Widget _buildListSkeleton(ColorScheme colorScheme, Color boneColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(widget.itemCount.clamp(1, 8), (index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            children: [
              _bone(40, 40, boneColor, radius: 10),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _bone(double.infinity, 14, boneColor),
                    const SizedBox(height: 8),
                    _bone(180, 11, boneColor),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              _bone(72, 26, boneColor, radius: 8),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildTableSkeleton(ColorScheme colorScheme, Color boneColor) {
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Expanded(flex: 2, child: _bone(double.infinity, 12, boneColor)),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: _bone(double.infinity, 12, boneColor)),
                const SizedBox(width: 16),
                Expanded(child: _bone(double.infinity, 12, boneColor)),
                const SizedBox(width: 16),
                _bone(72, 12, boneColor),
              ],
            ),
          ),
          const Divider(height: 1),
          ...List.generate(widget.itemCount.clamp(1, 8), (index) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: _bone(double.infinity, 13, boneColor),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 2,
                        child: _bone(double.infinity, 13, boneColor),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: _bone(double.infinity, 20, boneColor)),
                      const SizedBox(width: 16),
                      _bone(72, 26, boneColor, radius: 8),
                    ],
                  ),
                ),
                if (index < widget.itemCount.clamp(1, 8) - 1)
                  const Divider(height: 1),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildGridSkeleton(ColorScheme colorScheme, Color boneColor) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: List.generate(widget.itemCount.clamp(1, 6), (index) {
        return Container(
          width: 240,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _bone(34, 34, boneColor, radius: 8),
              const SizedBox(height: 12),
              _bone(140, 14, boneColor),
              const SizedBox(height: 8),
              _bone(190, 11, boneColor),
            ],
          ),
        );
      }),
    );
  }

  Widget _bone(
    double width,
    double height,
    Color color, {
    double radius = 6,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
