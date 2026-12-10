#include "store.h"

#include <QDir>
#include <QJsonArray>
#include <QJsonDocument>
#include <QSqlError>
#include <QSqlQuery>
#include <QSqlRecord>
#include <QUuid>

namespace {

QString nowIso() { return QDateTime::currentDateTimeUtc().toString(Qt::ISODate); }

QString json(const QJsonValue &v) {
    if (v.isArray())
        return QString::fromUtf8(QJsonDocument(v.toArray()).toJson(QJsonDocument::Compact));
    if (v.isObject())
        return QString::fromUtf8(QJsonDocument(v.toObject()).toJson(QJsonDocument::Compact));
    return {};
}

// SQLite stores a null QString as NULL, which the NOT NULL text columns
// reject; an empty string is what's meant.
QString nn(const QString &s) { return s.isNull() ? QStringLiteral("") : s; }

QVariant fromJson(const QString &text) {
    return QJsonDocument::fromJson(text.toUtf8()).toVariant();
}

QVariantMap rowMap(const QSqlQuery &q) {
    QVariantMap m;
    const QSqlRecord r = q.record();
    for (int i = 0; i < r.count(); ++i)
        m.insert(r.fieldName(i), q.value(i));
    return m;
}

// Opus 5.5 list prices in US dollars, and the web search fee, for the
// estimate shown in Settings. The Console's usage page is the real bill.
constexpr double kInputPerMillion = 4.0;
constexpr double kOutputPerMillion = 20.0;
constexpr double kPerSearch = 0.01;

} // namespace

QStringList Store::tierNames() { return {"Aware", "Understand", "Apply", "Evaluate", "Advise"}; }

Store::Store(const QString &directory) : m_directory(directory) {
    if (!QDir().mkpath(directory)) {
        m_error = QStringLiteral("Can't create the data folder %1").arg(directory);
        return;
    }
    m_connection = QUuid::createUuid().toString();
    m_db = QSqlDatabase::addDatabase("QSQLITE", m_connection);
    m_db.setDatabaseName(QDir(directory).filePath("primer.db"));
    if (!m_db.open()) {
        m_error = m_db.lastError().text();
        return;
    }
    exec("PRAGMA foreign_keys = ON");
    exec("PRAGMA journal_mode = WAL");
    exec("PRAGMA busy_timeout = 4000");
    m_ok = migrate();
}

Store::~Store() {
    m_db.close();
    m_db = QSqlDatabase();
    QSqlDatabase::removeDatabase(m_connection);
}

bool Store::exec(const QString &sql) {
    QSqlQuery q(m_db);
    if (!q.exec(sql)) {
        m_error = q.lastError().text() + " in: " + sql.left(80);
        return false;
    }
    return true;
}

bool Store::migrate() {
    QSqlQuery v(m_db);
    v.exec("PRAGMA user_version");
    const int version = v.next() ? v.value(0).toInt() : 0;
    if (version < 1 && !runMigration(firstSchema()))
        return false;
    // 2: which AI provider handled each request, so only Claude API use is costed.
    if (version < 2 && !runMigration({"ALTER TABLE ai_log ADD COLUMN provider TEXT NOT NULL DEFAULT 'anthropic'",
                                       "PRAGMA user_version = 2"}))
        return false;
    return true;
}

bool Store::runMigration(const QStringList &statements) {
    m_db.transaction();
    for (const QString &sql : statements)
        if (!exec(sql)) {
            m_db.rollback();
            return false;
        }
    return m_db.commit();
}

QStringList Store::firstSchema() {
    return {
        "CREATE TABLE captures (id INTEGER PRIMARY KEY, text TEXT NOT NULL, context TEXT NOT NULL DEFAULT '',"
        " sensitive INTEGER NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT 'pending', error TEXT NOT NULL DEFAULT '',"
        " subject_id INTEGER, created TEXT NOT NULL)",
        "CREATE TABLE subjects (id INTEGER PRIMARY KEY, title TEXT NOT NULL, aka TEXT NOT NULL DEFAULT '[]',"
        " one_liner TEXT NOT NULL DEFAULT '', domain TEXT NOT NULL DEFAULT '', prerequisites TEXT NOT NULL DEFAULT '[]',"
        " tier INTEGER NOT NULL DEFAULT 1, status TEXT NOT NULL DEFAULT 'draft', sensitive INTEGER NOT NULL DEFAULT 0,"
        " blank INTEGER NOT NULL DEFAULT 0, context TEXT NOT NULL DEFAULT '', capture_id INTEGER,"
        " created TEXT NOT NULL, updated TEXT NOT NULL)",
        "CREATE TABLE tiers (subject_id INTEGER NOT NULL REFERENCES subjects(id), tier INTEGER NOT NULL,"
        " goal TEXT NOT NULL DEFAULT '', material TEXT NOT NULL DEFAULT '', notes TEXT NOT NULL DEFAULT '',"
        " passed TEXT, PRIMARY KEY (subject_id, tier))",
        "CREATE TABLE resources (id INTEGER PRIMARY KEY, subject_id INTEGER NOT NULL REFERENCES subjects(id),"
        " tier INTEGER NOT NULL, title TEXT NOT NULL, url TEXT NOT NULL, kind TEXT NOT NULL DEFAULT 'article',"
        " site TEXT NOT NULL DEFAULT '', duration TEXT NOT NULL DEFAULT '', check_status TEXT NOT NULL DEFAULT 'ok',"
        " checked TEXT, user_added INTEGER NOT NULL DEFAULT 0)",
        "CREATE TABLE questions (id INTEGER PRIMARY KEY, subject_id INTEGER NOT NULL REFERENCES subjects(id),"
        " tier INTEGER NOT NULL, position INTEGER NOT NULL, kind TEXT NOT NULL, prompt TEXT NOT NULL,"
        " options TEXT NOT NULL DEFAULT '[]', answer TEXT NOT NULL, marking TEXT NOT NULL DEFAULT '')",
        "CREATE TABLE attempts (id INTEGER PRIMARY KEY, subject_id INTEGER NOT NULL REFERENCES subjects(id),"
        " tier INTEGER NOT NULL, taken TEXT NOT NULL, score REAL NOT NULL, passed INTEGER NOT NULL,"
        " details TEXT NOT NULL DEFAULT '[]')",
        "CREATE TABLE cards (id INTEGER PRIMARY KEY, subject_id INTEGER NOT NULL REFERENCES subjects(id),"
        " tier INTEGER NOT NULL DEFAULT 1, front TEXT NOT NULL, back TEXT NOT NULL, stability REAL NOT NULL DEFAULT 0,"
        " difficulty REAL NOT NULL DEFAULT 0, due TEXT NOT NULL, last_review TEXT, reps INTEGER NOT NULL DEFAULT 0,"
        " lapses INTEGER NOT NULL DEFAULT 0)",
        "CREATE TABLE sessions (id INTEGER PRIMARY KEY, subject_id INTEGER REFERENCES subjects(id), tier INTEGER,"
        " started TEXT NOT NULL, day TEXT NOT NULL, minutes INTEGER NOT NULL, reflection TEXT NOT NULL DEFAULT '')",
        "CREATE TABLE ai_log (id INTEGER PRIMARY KEY, at TEXT NOT NULL, kind TEXT NOT NULL, subject_id INTEGER,"
        " input_tokens INTEGER NOT NULL, output_tokens INTEGER NOT NULL, searches INTEGER NOT NULL, http INTEGER NOT NULL)",
        "CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)",
        "CREATE INDEX cards_due ON cards(due)",
        "CREATE INDEX sessions_day ON sessions(day)",
        "PRAGMA user_version = 1",
    };
}

// ------------------------------------------------------------------ captures

qint64 Store::addCapture(const QString &text, const QString &context, bool sensitive) {
    QSqlQuery q(m_db);
    q.prepare("INSERT INTO captures (text, context, sensitive, created) VALUES (?, ?, ?, ?)");
    q.addBindValue(nn(text.trimmed()));
    q.addBindValue(nn(context.trimmed()));
    q.addBindValue(sensitive ? 1 : 0);
    q.addBindValue(nowIso());
    return q.exec() ? q.lastInsertId().toLongLong() : 0;
}

void Store::setCapture(qint64 id, const QString &status, const QString &error, qint64 subjectId) {
    QSqlQuery q(m_db);
    q.prepare("UPDATE captures SET status = ?, error = ?, subject_id = COALESCE(NULLIF(?, 0), subject_id) WHERE id = ?");
    q.addBindValue(status);
    q.addBindValue(nn(error));
    q.addBindValue(subjectId);
    q.addBindValue(id);
    q.exec();
}

QVariantMap Store::capture(qint64 id) const {
    QSqlQuery q(m_db);
    q.prepare("SELECT * FROM captures WHERE id = ?");
    q.addBindValue(id);
    return q.exec() && q.next() ? rowMap(q) : QVariantMap{};
}

QVariantList Store::inbox() const {
    QSqlQuery q(m_db);
    q.exec("SELECT c.*, s.title AS subject_title, s.one_liner AS subject_one_liner FROM captures c"
           " LEFT JOIN subjects s ON s.id = c.subject_id"
           " WHERE c.status NOT IN ('done', 'discarded') ORDER BY c.id DESC");
    QVariantList out;
    while (q.next())
        out << rowMap(q);
    return out;
}

int Store::inboxCount() const {
    QSqlQuery q(m_db);
    q.exec("SELECT COUNT(*) FROM captures WHERE status NOT IN ('done', 'discarded')");
    return q.next() ? q.value(0).toInt() : 0;
}

// ------------------------------------------------------------------ subjects

qint64 Store::saveBuiltSubject(const QJsonObject &built, qint64 captureId, bool sensitive, const QString &context) {
    m_db.transaction();
    QSqlQuery q(m_db);
    q.prepare("INSERT INTO subjects (title, aka, one_liner, domain, prerequisites, status, sensitive, context, capture_id,"
              " created, updated) VALUES (?, ?, ?, ?, ?, 'draft', ?, ?, ?, ?, ?)");
    q.addBindValue(nn(built.value("title").toString()));
    q.addBindValue(json(built.value("aka")));
    q.addBindValue(nn(built.value("one_liner").toString()));
    q.addBindValue(nn(built.value("domain").toString()));
    q.addBindValue(json(built.value("prerequisites")));
    q.addBindValue(sensitive ? 1 : 0);
    q.addBindValue(nn(context));
    q.addBindValue(captureId ? QVariant(captureId) : QVariant());
    q.addBindValue(nowIso());
    q.addBindValue(nowIso());
    if (!q.exec()) {
        m_error = q.lastError().text();
        m_db.rollback();
        return 0;
    }
    const qint64 id = q.lastInsertId().toLongLong();
    const QJsonArray tiers = built.value("tiers").toArray();
    for (int t = 0; t < 5; ++t) {
        const QJsonObject tier = tiers.at(t).toObject();
        QSqlQuery ti(m_db);
        ti.prepare("INSERT INTO tiers (subject_id, tier, goal, material) VALUES (?, ?, ?, ?)");
        ti.addBindValue(id);
        ti.addBindValue(t + 1);
        ti.addBindValue(nn(tier.value("goal").toString()));
        ti.addBindValue(nn(tier.value("material").toString()));
        ti.exec();
        int position = 0;
        for (const auto &qv : tier.value("test").toArray()) {
            const QJsonObject question = qv.toObject();
            QSqlQuery qi(m_db);
            qi.prepare("INSERT INTO questions (subject_id, tier, position, kind, prompt, options, answer, marking)"
                       " VALUES (?, ?, ?, ?, ?, ?, ?, ?)");
            qi.addBindValue(id);
            qi.addBindValue(t + 1);
            qi.addBindValue(position++);
            qi.addBindValue(nn(question.value("kind").toString()));
            qi.addBindValue(nn(question.value("prompt").toString()));
            qi.addBindValue(json(question.value("options")));
            qi.addBindValue(nn(question.value("answer").toString()));
            qi.addBindValue(nn(question.value("marking").toString()));
            qi.exec();
        }
    }
    for (const auto &cv : built.value("flashcards").toArray()) {
        const QJsonObject c = cv.toObject();
        addCard(id, c.value("tier").toInt(1), c.value("front").toString(), c.value("back").toString());
    }
    m_db.commit();
    return id;
}

qint64 Store::addBlankSubject(const QString &title, const QString &context, bool sensitive) {
    QSqlQuery q(m_db);
    q.prepare("INSERT INTO subjects (title, status, sensitive, blank, context, created, updated)"
              " VALUES (?, 'active', ?, 1, ?, ?, ?)");
    q.addBindValue(nn(title.trimmed()));
    q.addBindValue(sensitive ? 1 : 0);
    q.addBindValue(nn(context));
    q.addBindValue(nowIso());
    q.addBindValue(nowIso());
    if (!q.exec())
        return 0;
    const qint64 id = q.lastInsertId().toLongLong();
    for (int t = 1; t <= 5; ++t) {
        QSqlQuery ti(m_db);
        ti.prepare("INSERT INTO tiers (subject_id, tier) VALUES (?, ?)");
        ti.addBindValue(id);
        ti.addBindValue(t);
        ti.exec();
    }
    return id;
}

void Store::setSubjectStatus(qint64 id, const QString &status) {
    QSqlQuery q(m_db);
    q.prepare("UPDATE subjects SET status = ?, updated = ? WHERE id = ?");
    q.addBindValue(status);
    q.addBindValue(nowIso());
    q.addBindValue(id);
    q.exec();
}

void Store::setSensitive(qint64 id, bool sensitive) {
    QSqlQuery q(m_db);
    q.prepare("UPDATE subjects SET sensitive = ? WHERE id = ?");
    q.addBindValue(sensitive ? 1 : 0);
    q.addBindValue(id);
    q.exec();
}

QVariantMap Store::subjectRow(const QSqlQuery &q) const {
    QVariantMap m = rowMap(q);
    m.insert("aka", fromJson(m.value("aka").toString()));
    m.insert("prerequisites", fromJson(m.value("prerequisites").toString()));
    m.insert("sensitive", m.value("sensitive").toInt() == 1);
    m.insert("blank", m.value("blank").toInt() == 1);
    const int tier = m.value("tier").toInt();
    m.insert("tierName", tier <= 5 ? tierNames().at(tier - 1) : QStringLiteral("Complete"));
    m.insert("complete", tier > 5);
    return m;
}

QVariantList Store::subjects(const QString &status) const {
    QSqlQuery q(m_db);
    q.prepare("SELECT s.*, (SELECT COUNT(*) FROM cards c WHERE c.subject_id = s.id) AS cards,"
              " (SELECT MAX(started) FROM sessions x WHERE x.subject_id = s.id) AS last_studied"
              " FROM subjects s WHERE status = ? ORDER BY domain, title COLLATE NOCASE");
    q.addBindValue(status);
    q.exec();
    QVariantList out;
    while (q.next())
        out << subjectRow(q);
    return out;
}

QVariantMap Store::subject(qint64 id) const {
    QSqlQuery q(m_db);
    q.prepare("SELECT * FROM subjects WHERE id = ?");
    q.addBindValue(id);
    if (!q.exec() || !q.next())
        return {};
    QVariantMap m = subjectRow(q);

    QVariantList tiers;
    QSqlQuery t(m_db);
    t.prepare("SELECT tier, goal, material, notes, passed,"
              " (SELECT COUNT(*) FROM questions x WHERE x.subject_id = t.subject_id AND x.tier = t.tier) AS questions"
              " FROM tiers t WHERE subject_id = ? ORDER BY tier");
    t.addBindValue(id);
    t.exec();
    while (t.next()) {
        QVariantMap tier = rowMap(t);
        tier.insert("name", tierNames().value(tier.value("tier").toInt() - 1));
        QVariantList resources;
        QSqlQuery r(m_db);
        r.prepare("SELECT * FROM resources WHERE subject_id = ? AND tier = ? ORDER BY user_added, id");
        r.addBindValue(id);
        r.addBindValue(tier.value("tier"));
        r.exec();
        while (r.next())
            resources << rowMap(r);
        tier.insert("resources", resources);
        QVariantList attempts;
        QSqlQuery a(m_db);
        a.prepare("SELECT taken, score, passed FROM attempts WHERE subject_id = ? AND tier = ? ORDER BY id DESC");
        a.addBindValue(id);
        a.addBindValue(tier.value("tier"));
        a.exec();
        while (a.next())
            attempts << rowMap(a);
        tier.insert("attempts", attempts);
        tiers << tier;
    }
    m.insert("tiers", tiers);
    QSqlQuery mins(m_db);
    mins.prepare("SELECT COALESCE(SUM(minutes), 0) FROM sessions WHERE subject_id = ?");
    mins.addBindValue(id);
    mins.exec();
    m.insert("minutes", mins.next() ? mins.value(0).toInt() : 0);
    return m;
}

qint64 Store::findSubject(const QString &title) const {
    const QString needle = title.trimmed().toLower();
    QSqlQuery q(m_db);
    q.exec("SELECT id, title, aka FROM subjects WHERE status != 'archived'");
    while (q.next()) {
        if (q.value(1).toString().toLower() == needle)
            return q.value(0).toLongLong();
        for (const auto &a : fromJson(q.value(2).toString()).toList())
            if (a.toString().toLower() == needle)
                return q.value(0).toLongLong();
    }
    return 0;
}

void Store::saveNotes(qint64 subjectId, int tier, const QString &notes) {
    QSqlQuery q(m_db);
    q.prepare("UPDATE tiers SET notes = ? WHERE subject_id = ? AND tier = ?");
    q.addBindValue(nn(notes));
    q.addBindValue(subjectId);
    q.addBindValue(tier);
    q.exec();
}

bool Store::completeTierByHand(qint64 subjectId) {
    const QVariantMap s = subject(subjectId);
    if (!s.value("blank").toBool() || s.value("complete").toBool())
        return false;
    recordAttempt(subjectId, s.value("tier").toInt(), 100, true, QJsonArray{QJsonObject{{"note", "Marked done by hand"}}});
    return true;
}

// ----------------------------------------------------------------- resources

void Store::addResource(qint64 subjectId, int tier, const QVariantMap &r) {
    QSqlQuery q(m_db);
    q.prepare("INSERT INTO resources (subject_id, tier, title, url, kind, site, duration, check_status, checked, user_added)"
              " VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)");
    q.addBindValue(subjectId);
    q.addBindValue(tier);
    q.addBindValue(nn(r.value("title").toString()));
    q.addBindValue(nn(r.value("url").toString()));
    q.addBindValue(r.value("kind", "article").toString());
    q.addBindValue(nn(r.value("site").toString()));
    q.addBindValue(nn(r.value("duration").toString()));
    q.addBindValue(r.value("check_status", "ok").toString());
    q.addBindValue(r.value("checked").toString().isEmpty() ? QVariant() : r.value("checked"));
    q.addBindValue(r.value("user_added").toBool() ? 1 : 0);
    q.exec();
}

void Store::removeResource(qint64 resourceId) {
    QSqlQuery q(m_db);
    q.prepare("DELETE FROM resources WHERE id = ?");
    q.addBindValue(resourceId);
    q.exec();
}

// --------------------------------------------------------------------- tests

QVariantList Store::questions(qint64 subjectId, int tier) const {
    QSqlQuery q(m_db);
    q.prepare("SELECT * FROM questions WHERE subject_id = ? AND tier = ? ORDER BY position");
    q.addBindValue(subjectId);
    q.addBindValue(tier);
    q.exec();
    QVariantList out;
    while (q.next()) {
        QVariantMap m = rowMap(q);
        m.insert("options", fromJson(m.value("options").toString()));
        out << m;
    }
    return out;
}

int Store::recordAttempt(qint64 subjectId, int tier, double score, bool passed, const QJsonArray &details) {
    QSqlQuery q(m_db);
    q.prepare("INSERT INTO attempts (subject_id, tier, taken, score, passed, details) VALUES (?, ?, ?, ?, ?, ?)");
    q.addBindValue(subjectId);
    q.addBindValue(tier);
    q.addBindValue(nowIso());
    q.addBindValue(score);
    q.addBindValue(passed ? 1 : 0);
    q.addBindValue(json(details));
    q.exec();
    const QVariantMap s = subject(subjectId);
    int current = s.value("tier").toInt();
    if (passed && tier == current) {
        QSqlQuery t(m_db);
        t.prepare("UPDATE tiers SET passed = ? WHERE subject_id = ? AND tier = ?");
        t.addBindValue(nowIso());
        t.addBindValue(subjectId);
        t.addBindValue(tier);
        t.exec();
        ++current;
        QSqlQuery u(m_db);
        u.prepare("UPDATE subjects SET tier = ?, updated = ? WHERE id = ?");
        u.addBindValue(current);
        u.addBindValue(nowIso());
        u.addBindValue(subjectId);
        u.exec();
    }
    return current;
}

// ---------------------------------------------------------------- flashcards

void Store::addCard(qint64 subjectId, int tier, const QString &front, const QString &back) {
    if (front.trimmed().isEmpty() || back.trimmed().isEmpty())
        return;
    QSqlQuery q(m_db);
    q.prepare("INSERT INTO cards (subject_id, tier, front, back, due) VALUES (?, ?, ?, ?, ?)");
    q.addBindValue(subjectId);
    q.addBindValue(tier);
    q.addBindValue(nn(front.trimmed()));
    q.addBindValue(nn(back.trimmed()));
    q.addBindValue(nowIso());
    q.exec();
}

QVariantList Store::dueCards(const QDateTime &now, int limit) const {
    // Cards from drafts and archived subjects wait; only active study is reviewed.
    QSqlQuery q(m_db);
    q.prepare("SELECT c.id, c.front, c.back, c.reps, c.stability, s.title AS subject, s.id AS subject_id, s.domain AS domain FROM cards c"
              " JOIN subjects s ON s.id = c.subject_id"
              " WHERE s.status = 'active' AND c.due <= ? AND c.tier <= s.tier ORDER BY c.due LIMIT ?");
    q.addBindValue(now.toUTC().toString(Qt::ISODate));
    q.addBindValue(limit);
    q.exec();
    QVariantList out;
    while (q.next())
        out << rowMap(q);
    return out;
}

int Store::dueCount(const QDateTime &now) const {
    QSqlQuery q(m_db);
    q.prepare("SELECT COUNT(*) FROM cards c JOIN subjects s ON s.id = c.subject_id"
              " WHERE s.status = 'active' AND c.due <= ? AND c.tier <= s.tier");
    q.addBindValue(now.toUTC().toString(Qt::ISODate));
    q.exec();
    return q.next() ? q.value(0).toInt() : 0;
}

Fsrs::Card Store::card(qint64 id) const {
    QSqlQuery q(m_db);
    q.prepare("SELECT stability, difficulty, last_review, due, reps, lapses FROM cards WHERE id = ?");
    q.addBindValue(id);
    Fsrs::Card c;
    if (q.exec() && q.next()) {
        c.stability = q.value(0).toDouble();
        c.difficulty = q.value(1).toDouble();
        c.lastReview = QDateTime::fromString(q.value(2).toString(), Qt::ISODate);
        c.due = QDateTime::fromString(q.value(3).toString(), Qt::ISODate);
        c.reps = q.value(4).toInt();
        c.lapses = q.value(5).toInt();
    }
    return c;
}

void Store::saveCard(qint64 id, const Fsrs::Card &c) {
    QSqlQuery q(m_db);
    q.prepare("UPDATE cards SET stability = ?, difficulty = ?, last_review = ?, due = ?, reps = ?, lapses = ? WHERE id = ?");
    q.addBindValue(c.stability);
    q.addBindValue(c.difficulty);
    q.addBindValue(c.lastReview.toUTC().toString(Qt::ISODate));
    q.addBindValue(c.due.toUTC().toString(Qt::ISODate));
    q.addBindValue(c.reps);
    q.addBindValue(c.lapses);
    q.addBindValue(id);
    q.exec();
}

// ------------------------------------------------------ sessions and record

void Store::addSession(qint64 subjectId, int tier, const QDateTime &started, int minutes, const QString &reflection) {
    QSqlQuery q(m_db);
    q.prepare("INSERT INTO sessions (subject_id, tier, started, day, minutes, reflection) VALUES (?, ?, ?, ?, ?, ?)");
    q.addBindValue(subjectId ? QVariant(subjectId) : QVariant());
    q.addBindValue(tier ? QVariant(tier) : QVariant());
    q.addBindValue(started.toUTC().toString(Qt::ISODate));
    q.addBindValue(started.toLocalTime().date().toString(Qt::ISODate));
    q.addBindValue(minutes);
    q.addBindValue(nn(reflection.trimmed()));
    q.exec();
}

int Store::minutesOn(const QDate &day) const {
    QSqlQuery q(m_db);
    q.prepare("SELECT COALESCE(SUM(minutes), 0) FROM sessions WHERE day = ?");
    q.addBindValue(day.toString(Qt::ISODate));
    q.exec();
    return q.next() ? q.value(0).toInt() : 0;
}

int Store::streak(const QDate &today) const {
    QDate day = minutesOn(today) > 0 ? today : today.addDays(-1);
    int n = 0;
    while (minutesOn(day) > 0) {
        ++n;
        day = day.addDays(-1);
    }
    return n;
}

QVariantList Store::history(int days) const {
    QVariantList out;
    const QDate today = QDate::currentDate();
    for (int i = days - 1; i >= 0; --i) {
        const QDate d = today.addDays(-i);
        out << QVariantMap{{"date", d.toString(Qt::ISODate)}, {"minutes", minutesOn(d)}};
    }
    return out;
}

QVariantList Store::record() const {
    QVariantList out;
    QSqlQuery q(m_db);
    q.exec("SELECT 'Study session' AS kind, x.started AS at, s.title AS subject, x.tier AS tier, x.minutes AS minutes,"
           " NULL AS score, x.reflection AS detail FROM sessions x LEFT JOIN subjects s ON s.id = x.subject_id"
           " UNION ALL"
           " SELECT CASE WHEN a.passed = 1 THEN 'Test passed' ELSE 'Test attempted' END, a.taken, s.title, a.tier, NULL,"
           " a.score, '' FROM attempts a JOIN subjects s ON s.id = a.subject_id"
           " ORDER BY at");
    while (q.next()) {
        QVariantMap m = rowMap(q);
        const int tier = m.value("tier").toInt();
        m.insert("tierName", tier >= 1 && tier <= 5 ? tierNames().at(tier - 1) : QString());
        out << m;
    }
    return out;
}

QVariantMap Store::totals() const {
    QVariantMap m;
    QSqlQuery q(m_db);
    q.exec("SELECT COALESCE(SUM(minutes), 0), COUNT(*) FROM sessions");
    if (q.next()) {
        m.insert("minutes", q.value(0).toInt());
        m.insert("sessions", q.value(1).toInt());
    }
    q.exec("SELECT COUNT(*), COALESCE(SUM(passed), 0) FROM attempts");
    if (q.next()) {
        m.insert("attempts", q.value(0).toInt());
        m.insert("tiersPassed", q.value(1).toInt());
    }
    q.exec("SELECT COUNT(*) FROM subjects WHERE status = 'active'");
    if (q.next())
        m.insert("subjects", q.value(0).toInt());
    return m;
}

// -------------------------------------------------------------------- AI log

void Store::logAi(const QString &kind, qint64 subjectId, int inputTokens, int outputTokens, int searches, int http,
                  const QString &provider) {
    QSqlQuery q(m_db);
    q.prepare("INSERT INTO ai_log (at, kind, subject_id, input_tokens, output_tokens, searches, http, provider)"
              " VALUES (?, ?, ?, ?, ?, ?, ?, ?)");
    q.addBindValue(nowIso());
    q.addBindValue(kind);
    q.addBindValue(subjectId ? QVariant(subjectId) : QVariant());
    q.addBindValue(inputTokens);
    q.addBindValue(outputTokens);
    q.addBindValue(searches);
    q.addBindValue(http);
    q.addBindValue(provider);
    q.exec();
}

QVariantMap Store::aiUsage(const QDate &month) const {
    QSqlQuery q(m_db);
    // Every request counts; only Claude API requests are costed, since a plan
    // or a local model has no per-token price Primer can know.
    q.prepare("SELECT COALESCE(SUM(input_tokens), 0), COALESCE(SUM(output_tokens), 0), COALESCE(SUM(searches), 0), COUNT(*),"
              " COALESCE(SUM(CASE WHEN provider = 'anthropic' THEN input_tokens END), 0),"
              " COALESCE(SUM(CASE WHEN provider = 'anthropic' THEN output_tokens END), 0),"
              " COALESCE(SUM(CASE WHEN provider = 'anthropic' THEN searches END), 0)"
              " FROM ai_log WHERE substr(at, 1, 7) = ?");
    q.addBindValue(month.toString("yyyy-MM"));
    q.exec();
    QVariantMap m;
    if (q.next()) {
        const double in = q.value(0).toDouble(), out = q.value(1).toDouble(), searches = q.value(2).toDouble();
        m.insert("inputTokens", qint64(in));
        m.insert("outputTokens", qint64(out));
        m.insert("searches", int(searches));
        m.insert("requests", q.value(3).toInt());
        m.insert("cost", q.value(4).toDouble() / 1e6 * kInputPerMillion + q.value(5).toDouble() / 1e6 * kOutputPerMillion
                             + q.value(6).toDouble() * kPerSearch);
    }
    return m;
}

// ------------------------------------------------------------------ settings

QString Store::setting(const QString &key, const QString &fallback) const {
    QSqlQuery q(m_db);
    q.prepare("SELECT value FROM settings WHERE key = ?");
    q.addBindValue(key);
    return q.exec() && q.next() ? q.value(0).toString() : fallback;
}

void Store::setSetting(const QString &key, const QString &value) {
    QSqlQuery q(m_db);
    q.prepare("INSERT INTO settings (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value");
    q.addBindValue(key);
    q.addBindValue(nn(value));
    q.exec();
}
