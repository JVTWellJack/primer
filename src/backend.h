#pragma once

#include <QObject>
#include <QVariantList>
#include <QVariantMap>

class Ai;
class Store;

// The app's state and actions for QML and the command line. Lists are
// returned as plain variant lists; `revision` goes up whenever anything
// changes, so bindings that read it re-query.
class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(int revision READ revision NOTIFY changed)
    Q_PROPERTY(int dailyGoal READ dailyGoal WRITE setDailyGoal NOTIFY changed)
    Q_PROPERTY(int focusMinutes READ focusMinutes WRITE setFocusMinutes NOTIFY changed)
    Q_PROPERTY(int remindHour READ remindHour WRITE setRemindHour NOTIFY changed)
    Q_PROPERTY(bool autoBuild READ autoBuild WRITE setAutoBuild NOTIFY changed)
    Q_PROPERTY(QString dataDirectory READ dataDirectory CONSTANT)

public:
    Backend(Store &store, Ai &ai, QObject *parent = nullptr);

    int revision() const { return m_revision; }
    int dailyGoal() const;
    void setDailyGoal(int minutes);
    int focusMinutes() const;
    void setFocusMinutes(int minutes);
    int remindHour() const;
    void setRemindHour(int hour);
    bool autoBuild() const;
    void setAutoBuild(bool on);
    QString dataDirectory() const;

    // ---- capture and inbox ----
    // Saves a capture and, unless sensitive or auto-build is off, starts
    // building it. Returns the capture id, or 0 for empty text.
    Q_INVOKABLE qint64 capture(const QString &text, const QString &context = {}, bool sensitive = false);
    Q_INVOKABLE QVariantList inbox() const;
    Q_INVOKABLE int inboxCount() const;
    Q_INVOKABLE bool build(qint64 captureId);
    Q_INVOKABLE void acceptDraft(qint64 captureId);   // the draft subject becomes active
    Q_INVOKABLE void discardCapture(qint64 captureId);
    Q_INVOKABLE qint64 createBlank(qint64 captureId);   // for sensitive captures
    Q_INVOKABLE qint64 existingSubject(const QString &text) const;
    // Builds captures saved while no window was open (the capture window and
    // the command line only save). On startup, also restarts builds that
    // were cut off when the app last closed.
    void processPending(bool startup);
    // The capture window saves and quits, so it leaves building to the main window.
    void setBuildOnCapture(bool on) { m_buildOnCapture = on; }
    Q_INVOKABLE void mergeInto(qint64 captureId, qint64 subjectId);   // already known: note it on that subject

    // ---- subjects ----
    Q_INVOKABLE QVariantList subjects(const QString &status = "active") const;
    Q_INVOKABLE QVariantMap subject(qint64 id) const;
    Q_INVOKABLE void archive(qint64 id);
    Q_INVOKABLE void restore(qint64 id);
    Q_INVOKABLE void setSensitive(qint64 id, bool sensitive);
    Q_INVOKABLE void saveNotes(qint64 subjectId, int tier, const QString &notes);
    Q_INVOKABLE bool addResource(qint64 subjectId, int tier, const QString &title, const QString &url);
    Q_INVOKABLE void removeResource(qint64 resourceId);
    Q_INVOKABLE bool completeTierByHand(qint64 subjectId);
    Q_INVOKABLE QStringList tierNames() const;

    // ---- tests ----
    // The questions for a tier without answers, choices shuffled.
    Q_INVOKABLE QVariantList startTest(qint64 subjectId, int tier) const;
    // Marks a test. `responses` is a list of strings in question order.
    // Choice questions are marked here; short answers go to Claude unless the
    // subject is sensitive or there's no key, in which case the result asks
    // the user to mark them against the model answer (selfMark).
    // Emits testMarked(token, result).
    Q_INVOKABLE QString submitTest(qint64 subjectId, int tier, const QVariantList &responses);
    // Finishes a test after self-marking: `selfScores` maps question index to 0 or 1.
    Q_INVOKABLE QVariantMap finishSelfMarked(const QString &token, const QVariantMap &selfScores);

    // ---- flashcards ----
    Q_INVOKABLE QVariantList dueCards() const;
    Q_INVOKABLE int dueCount() const;
    Q_INVOKABLE QVariantMap rateCard(qint64 cardId, int rating);   // 1 again, 2 hard, 3 good, 4 easy
    Q_INVOKABLE void addCard(qint64 subjectId, const QString &front, const QString &back);

    // ---- focus sessions and record ----
    Q_INVOKABLE void logSession(qint64 subjectId, int tier, int minutes, const QString &reflection);
    Q_INVOKABLE QVariantMap today() const;   // minutes, goal, streak, due, inbox, continue, history
    Q_INVOKABLE QVariantList record() const;
    Q_INVOKABLE QVariantMap totals() const;
    Q_INVOKABLE bool exportCsv(const QString &path, QString *error = nullptr) const;
    Q_INVOKABLE bool exportPdf(const QString &path, QString *error = nullptr) const;
    Q_INVOKABLE QString exportRecord(const QString &format);   // to ~/Documents, returns the path or ""

    // ---- presentation helpers ----
    Q_INVOKABLE QVariantList markdownBlocks(const QString &markdown) const;
    Q_INVOKABLE QString inlineHtml(const QString &text, const QString &codeBackground, const QString &codeColor,
                                   const QString &monoFont) const;
    Q_INVOKABLE void copyText(const QString &text) const;
    // Days until a card comes back for each rating: {1: d, 2: d, 3: d, 4: d}
    // (0 means later today).
    Q_INVOKABLE QVariantMap previewRatings(qint64 cardId) const;

    // ---- AI usage ----
    Q_INVOKABLE QVariantMap aiUsage() const;

    // The morning notification text, or "" when there's nothing to say.
    QString digest() const;

    static constexpr double kPassMark = 0.8;

signals:
    void changed();
    void toast(const QString &message, bool error);
    void testMarked(const QString &token, const QVariantMap &result);

private:
    void bump();
    void finishTest(const QString &token);

    struct PendingTest {
        qint64 subjectId = 0;
        int tier = 0;
        QVariantList items;   // [{index, kind, prompt, response, answer, marking, score, feedback}]
    };

    Store &m_store;
    Ai &m_ai;
    int m_revision = 0;
    int m_tokens = 0;
    int m_lastInbox = -1;
    bool m_buildOnCapture = true;
    QHash<QString, PendingTest> m_tests;
    QHash<qint64, QString> m_steps;   // what each build is doing now
};
