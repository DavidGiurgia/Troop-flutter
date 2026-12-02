import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/state/post_store.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/core/utils/format.dart';
import 'package:zic_flutter/shared/widgets/feedback.dart';

/// Tap an option to vote; tap your vote again to take it back.
/// Results show once you voted (or for your own poll).
class PollView extends ConsumerWidget {
  final Post post;

  const PollView({super.key, required this.post});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final poll = post.poll!;
    final showResults = poll.hasVoted || post.isMine;

    Future<void> vote(int option) => runGuarded(
      context,
      () => ref.read(postStoreProvider.notifier).vote(post.id, option),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < poll.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _OptionBar(
              text: poll.options[i].text,
              share: poll.share(i),
              selected: poll.myVote == i,
              showResults: showResults,
              onTap: () => vote(i),
            ),
          ),
        Text(
          plural(poll.totalVotes, 'vote'),
          style: TextStyle(color: context.muted, fontSize: 13),
        ),
      ],
    );
  }
}

class _OptionBar extends StatelessWidget {
  final String text;
  final double share;
  final bool selected;
  final bool showResults;
  final VoidCallback onTap;

  const _OptionBar({
    required this.text,
    required this.share,
    required this.selected,
    required this.showResults,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    return InkWell(
      borderRadius: radius,
      onTap: onTap,
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: selected ? context.foreground : context.hairline,
            width: selected ? 1.2 : 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            children: [
              if (showResults)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: share),
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOut,
                  builder: (_, value, _) => FractionallySizedBox(
                    widthFactor: value,
                    heightFactor: 1,
                    child: Container(
                      color: selected
                          ? AppColors.accent.withValues(alpha: 0.18)
                          : context.subtle,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                    if (selected)
                      const Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: Icon(Icons.check_circle, size: 16),
                      ),
                    if (showResults)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          '${(share * 100).round()}%',
                          style: TextStyle(
                            color: context.muted,
                            fontSize: 13,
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
