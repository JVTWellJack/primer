#pragma once

#include <QDateTime>

// The FSRS-5 spaced repetition scheduler, as used by Anki. Each card keeps a
// stability (days until recall drops to 90%) and a difficulty (1-10); each
// review updates both from the rating and how much time has passed. The
// default parameters are FSRS-5's published defaults, which suit a new user
// with no review history to optimise from.
namespace Fsrs {

enum Rating { Again = 1, Hard = 2, Good = 3, Easy = 4 };

struct Card {
    double stability = 0;   // 0 means the card has never been reviewed
    double difficulty = 0;
    QDateTime lastReview;
    QDateTime due;
    int reps = 0;
    int lapses = 0;
};

// The chance of recalling a card `elapsedDays` after its last review.
double retrievability(double elapsedDays, double stability);

// The card after a review with `rating` at `now`. The next due time aims
// for `desiredRetention` (0.9 means a 90% chance of remembering).
Card review(const Card &card, Rating rating, const QDateTime &now, double desiredRetention = 0.9);

// Days until recall falls to `desiredRetention`, at least one.
int intervalDays(double stability, double desiredRetention = 0.9);

} // namespace Fsrs
