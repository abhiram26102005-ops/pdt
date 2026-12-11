import 'package:flutter/material.dart';

import 'design.dart';
import 'domain.dart';
import 'state.dart';

class Ratings extends StatefulWidget {
  const Ratings(this.state, this.person, {super.key});
  final ExchangeState state;
  final Person person;

  @override
  State<Ratings> createState() => _RatingsState();
}

class _RatingsState extends State<Ratings> {
  late Future<List<Json>> reviews = widget.state.reviewsFor(widget.person.id);
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Json>>(
    future: reviews,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Skeleton();
      }
      final person = widget.person;
      final entries = snapshot.data ?? [];
      final stars = entries.fold<num>(
        person.rating,
        (total, review) => total + (review['stars'] as int),
      );
      final count = entries.length + (person.rating > 0 ? 1 : 0);
      if (snapshot.hasError) {
        return Panel(
          child: Row(
            children: [
              const Expanded(child: Text('Reviews are unavailable.')),
              TextButton(
                onPressed: () => setState(
                  () => reviews = widget.state.reviewsFor(person.id),
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        );
      }
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              count == 0
                  ? 'No reviews yet.'
                  : '★ ${(stars / count).toStringAsFixed(1)} · $count ${count == 1 ? 'review' : 'reviews'}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (person.review.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text('“${person.review}”'),
              if (!widget.state.online) const Text('Fictional sample review'),
            ],
            for (final review in entries) ...[
              const Divider(height: 20),
              Text('${review['stars']}/5 · ${review['text']}'),
            ],
          ],
        ),
      );
    },
  );
}

class ReviewEditor extends StatefulWidget {
  const ReviewEditor(this.state, this.exchange, {super.key});
  final ExchangeState state;
  final Exchange exchange;

  @override
  State<ReviewEditor> createState() => _ReviewEditorState();
}

class _ReviewEditorState extends State<ReviewEditor> {
  final form = GlobalKey<FormState>();
  final comment = TextEditingController();
  int stars = 5;
  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) => AlertDialog(
      title: const Text('Review your exchange'),
      content: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Rating: $stars/5'),
              Slider(
                value: stars.toDouble(),
                min: 1,
                max: 5,
                divisions: 4,
                label: '$stars',
                onChanged: (value) => setState(() => stars = value.round()),
              ),
              TextFormField(
                controller: comment,
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Your experience'),
                validator: (text) => (text ?? '').trim().isEmpty
                    ? 'Write a short review.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: widget.state.busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: widget.state.busy
              ? null
              : () async {
                  if (!form.currentState!.validate()) return;
                  final passed = await perform(
                    context,
                    widget.state,
                    () => widget.state.submitReview(
                      widget.exchange,
                      stars,
                      comment.text,
                    ),
                  );
                  if (passed && context.mounted) Navigator.pop(context);
                },
          child: const Text('Submit review'),
        ),
      ],
    ),
  );
}
