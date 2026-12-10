#include "fsrs.h"

#include <algorithm>
#include <cmath>

namespace Fsrs {
namespace {

// FSRS-5 default weights.
constexpr double w[19] = {0.40255, 1.18385, 3.173, 15.69105, 7.1949, 0.5345, 1.4604, 0.0046, 1.54575, 0.1192,
                          1.01925, 1.9395, 0.11, 0.29605, 2.2698, 0.2315, 2.9898, 0.51655, 0.6621};
constexpr double kDecay = -0.5;
constexpr double kFactor = 19.0 / 81.0;   // makes R = 0.9 when t = S

double clampDifficulty(double d) { return std::clamp(d, 1.0, 10.0); }

double initialDifficulty(int g) { return clampDifficulty(w[4] - std::exp(w[5] * (g - 1)) + 1); }

double nextDifficulty(double d, int g) {
    const double delta = -w[6] * (g - 3);
    const double damped = d + delta * (10 - d) / 9;          // smaller steps near the top
    const double reverted = w[7] * initialDifficulty(Easy) + (1 - w[7]) * damped;   // drift back to the mean
    return clampDifficulty(reverted);
}

double recallStability(double d, double s, double r, int g) {
    const double hard = g == Hard ? w[15] : 1.0;
    const double easy = g == Easy ? w[16] : 1.0;
    return s * (std::exp(w[8]) * (11 - d) * std::pow(s, -w[9]) * (std::exp(w[10] * (1 - r)) - 1) * hard * easy + 1);
}

double forgetStability(double d, double s, double r) {
    const double next = w[11] * std::pow(d, -w[12]) * (std::pow(s + 1, w[13]) - 1) * std::exp(w[14] * (1 - r));
    return std::min(next, s);
}

double sameDayStability(double s, int g) { return s * std::exp(w[17] * (g - 3 + w[18])); }

} // namespace

double retrievability(double elapsedDays, double stability) {
    if (stability <= 0)
        return 0;
    return std::pow(1 + kFactor * std::max(0.0, elapsedDays) / stability, kDecay);
}

int intervalDays(double stability, double desiredRetention) {
    const double days = stability / kFactor * (std::pow(desiredRetention, 1 / kDecay) - 1);
    return std::max(1, int(std::lround(days)));
}

Card review(const Card &card, Rating rating, const QDateTime &now, double desiredRetention) {
    Card next = card;
    const int g = int(rating);
    if (card.stability <= 0) {
        next.stability = w[g - 1];
        next.difficulty = initialDifficulty(g);
    } else {
        const double elapsed = card.lastReview.isValid() ? card.lastReview.secsTo(now) / 86400.0 : 0;
        if (elapsed < 1) {
            next.stability = sameDayStability(card.stability, g);
        } else {
            const double r = retrievability(elapsed, card.stability);
            next.stability = g == Again ? forgetStability(card.difficulty, card.stability, r)
                                        : recallStability(card.difficulty, card.stability, r, g);
        }
        next.difficulty = nextDifficulty(card.difficulty, g);
    }
    next.stability = std::max(0.01, next.stability);
    next.reps = card.reps + 1;
    if (rating == Again) {
        next.lapses = card.lapses + 1;
        // A forgotten card comes back in ten minutes, within the same sitting.
        next.due = now.addSecs(10 * 60);
    } else {
        next.due = now.addDays(intervalDays(next.stability, desiredRetention));
    }
    next.lastReview = now;
    return next;
}

} // namespace Fsrs
