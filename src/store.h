#pragma once

#include <QDateTime>
#include <QJsonObject>
#include <QSqlDatabase>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

#include "fsrs.h"

// Everything Primer keeps, in one SQLite file (primer.db) in the data
// directory. The learning record (sessions, test attempts, tiers passed) is
// never deleted: archiving a subject hides it but keeps its history, so the
// record stays complete for RPL or CPD later.
class Store {
public:
    explicit Store(const QString &directory);
    ~Store();

    bool isOpen() const { return m_ok; }
    QString error() const { return m_error; }
    QString directory() const { return m_directory; }

    static QStringList tierNames();   // Aware, Understand, Apply, Evaluate, Advise

    // ---- captures (the inbox) ----
    qint64 addCapture(const QString &text, const QString &context, bool sensitive);
    // status: pending, building, ready (a draft subject waits), failed, done, discarded
    void setCapture(qint64 id, const QString &status, const QString &error = {}, qint64 subjectId = 0);
    QVariantMap capture(qint64 id) const;
    QVariantList inbox() const;      // everything not done or discarded, newest first
    int inboxCount() const;

    // ---- subjects ----
    // Saves a subject Claude built (see Ai::subjectSchema) as a draft.
    qint64 saveBuiltSubject(const QJsonObject &built, qint64 captureId, bool sensitive, const QString &context);
    // A subject with empty tiers and no tests, for sensitive topics the user
    // writes up themselves. Its tiers are marked done by hand.
    qint64 addBlankSubject(const QString &title, const QString &context, bool sensitive);
    void setSubjectStatus(qint64 id, const QString &status);   // draft, active, archived
    void setSensitive(qint64 id, bool sensitive);
    QVariantList subjects(const QString &status = "active") const;
    QVariantMap subject(qint64 id) const;   // with tiers, resources and attempts
    qint64 findSubject(const QString &title) const;   // by title or synonym, 0 if none
    void saveNotes(qint64 subjectId, int tier, const QString &notes);
    // Marks the current tier passed without a test (blank subjects only).
    bool completeTierByHand(qint64 subjectId);

    // ---- resources ----
    void addResource(qint64 subjectId, int tier, const QVariantMap &resource);
    void removeResource(qint64 resourceId);

    // ---- tests ----
    QVariantList questions(qint64 subjectId, int tier) const;   // includes model answers
    // Records an attempt; a pass on the subject's current tier moves it up.
    // Returns the subject's tier afterwards.
    int recordAttempt(qint64 subjectId, int tier, double score, bool passed, const QJsonArray &details);

    // ---- flashcards ----
    QVariantList dueCards(const QDateTime &now, int limit = 50) const;
    int dueCount(const QDateTime &now) const;
    Fsrs::Card card(qint64 id) const;
    void saveCard(qint64 id, const Fsrs::Card &card);
    void addCard(qint64 subjectId, int tier, const QString &front, const QString &back);

    // ---- focus sessions and the learning record ----
    void addSession(qint64 subjectId, int tier, const QDateTime &started, int minutes, const QString &reflection);
    int minutesOn(const QDate &day) const;
    int streak(const QDate &today) const;   // consecutive days with any study, ending today or yesterday
    QVariantList history(int days) const;   // [{date, minutes}] for the last n days
    // Every session, attempt and tier passed, oldest first, for export.
    QVariantList record() const;
    QVariantMap totals() const;   // minutes, sessions, attempts, tiersPassed, subjects

    // ---- AI usage ----
    void logAi(const QString &kind, qint64 subjectId, int inputTokens, int outputTokens, int searches, int http,
               const QString &provider = QStringLiteral("anthropic"));
    QVariantMap aiUsage(const QDate &month) const;   // tokens, searches, estimated cost in USD

    // ---- settings ----
    QString setting(const QString &key, const QString &fallback = {}) const;
    void setSetting(const QString &key, const QString &value);

private:
    bool migrate();
    bool runMigration(const QStringList &statements);
    static QStringList firstSchema();
    bool exec(const QString &sql);
    QVariantMap subjectRow(const class QSqlQuery &q) const;

    QString m_directory;
    QString m_connection;
    QSqlDatabase m_db;
    bool m_ok = false;
    QString m_error;
};
