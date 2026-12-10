#include "backend.h"

#include "ai.h"
#include "markdown.h"
#include "store.h"

#include <QDir>
#include <QClipboard>
#include <QFile>
#include <QGuiApplication>
#include <QPageSize>
#include <QPdfWriter>
#include <QRandomGenerator>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTextDocument>
#include <QUrl>

#include <algorithm>

Backend::Backend(Store &store, Ai &ai, QObject *parent) : QObject(parent), m_store(store), m_ai(ai) {
    connect(&m_ai, &Ai::buildProgress, this, [this](qint64 captureId, const QString &step) {
        m_steps.insert(captureId, step);
        bump();
    });
    connect(&m_ai, &Ai::buildFinished, this, [this](qint64 captureId, qint64 subjectId, const QString &error) {
        m_steps.remove(captureId);
        const QString term = m_store.capture(captureId).value("text").toString();
        if (subjectId)
            emit toast(error.isEmpty() ? tr("\"%1\" is ready in your inbox.").arg(term) : error, !error.isEmpty());
        else
            emit toast(tr("Couldn't build \"%1\": %2").arg(term, error), true);
        bump();
    });
    connect(&m_ai, &Ai::marked, this, [this](const QString &token, const QVariantMap &result) {
        if (!m_tests.contains(token))
            return;
        PendingTest &test = m_tests[token];
        if (!result.value("ok").toBool()) {
            // Fall back to marking by hand rather than losing the attempt.
            QVariantMap out{{"ok", true}, {"token", token}, {"selfMark", true}, {"items", test.items},
                            {"error", result.value("error")}};
            emit testMarked(token, out);
            return;
        }
        for (const auto &rv : result.value("results").toList()) {
            const QVariantMap r = rv.toMap();
            for (auto &iv : test.items) {
                QVariantMap item = iv.toMap();
                if (item.value("index").toInt() == r.value("index").toInt() && item.value("kind") == "short") {
                    item.insert("score", r.value("score"));
                    item.insert("feedback", r.value("feedback"));
                    iv = item;
                }
            }
        }
        finishTest(token);
    });
}

void Backend::bump() {
    ++m_revision;
    emit changed();
}

// ------------------------------------------------------------------ settings

int Backend::dailyGoal() const { return m_store.setting("dailyGoal", "60").toInt(); }
void Backend::setDailyGoal(int minutes) {
    m_store.setSetting("dailyGoal", QString::number(std::clamp(minutes, 5, 480)));
    bump();
}
int Backend::focusMinutes() const { return m_store.setting("focusMinutes", "25").toInt(); }
void Backend::setFocusMinutes(int minutes) {
    m_store.setSetting("focusMinutes", QString::number(std::clamp(minutes, 5, 90)));
    bump();
}
int Backend::remindHour() const { return m_store.setting("remindHour", "8").toInt(); }
void Backend::setRemindHour(int hour) {
    m_store.setSetting("remindHour", QString::number(std::clamp(hour, -1, 23)));   // -1 turns it off
    bump();
}
bool Backend::autoBuild() const { return m_store.setting("autoBuild", "on") == "on"; }
void Backend::setAutoBuild(bool on) {
    m_store.setSetting("autoBuild", on ? "on" : "off");
    bump();
}
QString Backend::dataDirectory() const { return m_store.directory(); }
QStringList Backend::tierNames() const { return Store::tierNames(); }

// ------------------------------------------------------------------- capture

qint64 Backend::capture(const QString &text, const QString &context, bool sensitive) {
    if (text.trimmed().isEmpty())
        return 0;
    const qint64 id = m_store.addCapture(text.left(300), context.left(2000), sensitive);
    if (id && m_buildOnCapture && !sensitive && autoBuild() && m_ai.keyStored())
        m_ai.build(id);
    bump();
    return id;
}

QVariantList Backend::inbox() const {
    QVariantList out;
    for (const auto &v : m_store.inbox()) {
        QVariantMap m = v.toMap();
        m.insert("sensitive", m.value("sensitive").toInt() == 1);
        m.insert("step", m_steps.value(m.value("id").toLongLong()));
        const qint64 known = m_store.findSubject(m.value("text").toString());
        if (known && known != m.value("subject_id").toLongLong())
            m.insert("existing", known);
        out << m;
    }
    return out;
}

int Backend::inboxCount() const { return m_store.inboxCount(); }

bool Backend::build(qint64 captureId) {
    const bool started = m_ai.build(captureId);
    bump();
    return started;
}

void Backend::acceptDraft(qint64 captureId) {
    const qint64 subjectId = m_store.capture(captureId).value("subject_id").toLongLong();
    if (!subjectId)
        return;
    m_store.setSubjectStatus(subjectId, "active");
    m_store.setCapture(captureId, "done");
    bump();
}

void Backend::discardCapture(qint64 captureId) {
    const QVariantMap c = m_store.capture(captureId);
    const qint64 subjectId = c.value("subject_id").toLongLong();
    // A draft that was never accepted goes with it; an accepted subject stays.
    if (subjectId && m_store.subject(subjectId).value("status") == "draft")
        m_store.setSubjectStatus(subjectId, "archived");
    m_store.setCapture(captureId, "discarded");
    bump();
}

qint64 Backend::createBlank(qint64 captureId) {
    const QVariantMap c = m_store.capture(captureId);
    const qint64 id = m_store.addBlankSubject(c.value("text").toString(), c.value("context").toString(),
                                              c.value("sensitive").toInt() == 1);
    if (id)
        m_store.setCapture(captureId, "done", {}, id);
    bump();
    return id;
}

void Backend::processPending(bool startup) {
    const QVariantList items = m_store.inbox();
    for (const auto &v : items) {
        const QVariantMap c = v.toMap();
        const qint64 id = c.value("id").toLongLong();
        const QString status = c.value("status").toString();
        if (startup && status == "building")
            m_store.setCapture(id, c.value("subject_id").toLongLong() ? "ready" : "pending");
        if ((status == "pending" || (startup && status == "building" && !c.value("subject_id").toLongLong()))
            && c.value("sensitive").toInt() == 0 && autoBuild() && m_ai.keyStored())
            m_ai.build(id);
    }
    if (items.size() != m_lastInbox) {
        m_lastInbox = items.size();
        bump();
    }
}

qint64 Backend::existingSubject(const QString &text) const { return m_store.findSubject(text); }

void Backend::mergeInto(qint64 captureId, qint64 subjectId) {
    const QVariantMap c = m_store.capture(captureId);
    const QVariantMap s = m_store.subject(subjectId);
    if (s.isEmpty())
        return;
    const int tier = std::min(5, s.value("tier").toInt());
    const QString note = s.value("tiers").toList().value(tier - 1).toMap().value("notes").toString();
    QString line = QStringLiteral("- %1 (%2)").arg(c.value("text").toString(), QDate::currentDate().toString(Qt::ISODate));
    if (!c.value("context").toString().isEmpty())
        line += ": " + c.value("context").toString();
    m_store.saveNotes(subjectId, tier, note.isEmpty() ? line : note + "\n" + line);
    m_store.setCapture(captureId, "done", {}, subjectId);
    bump();
}

// ------------------------------------------------------------------ subjects

QVariantList Backend::subjects(const QString &status) const { return m_store.subjects(status); }
QVariantMap Backend::subject(qint64 id) const { return m_store.subject(id); }

void Backend::archive(qint64 id) {
    m_store.setSubjectStatus(id, "archived");
    bump();
}

void Backend::restore(qint64 id) {
    m_store.setSubjectStatus(id, "active");
    bump();
}

void Backend::setSensitive(qint64 id, bool sensitive) {
    m_store.setSensitive(id, sensitive);
    bump();
}

void Backend::saveNotes(qint64 subjectId, int tier, const QString &notes) {
    m_store.saveNotes(subjectId, tier, notes);
    bump();
}

bool Backend::addResource(qint64 subjectId, int tier, const QString &title, const QString &url) {
    QUrl u = QUrl::fromUserInput(url.trimmed());
    if (!u.isValid() || (u.host().isEmpty() && !u.isLocalFile()))
        return false;
    const QString kind = LinkCheck::isYouTube(u) ? "video" : u.isLocalFile() ? "file" : "article";
    m_store.addResource(subjectId, tier, {{"title", title.trimmed().isEmpty() ? u.toDisplayString() : title.trimmed()},
                                          {"url", u.toString()}, {"kind", kind}, {"site", u.host()},
                                          {"check_status", "own"}, {"user_added", true}});
    bump();
    return true;
}

void Backend::removeResource(qint64 resourceId) {
    m_store.removeResource(resourceId);
    bump();
}

bool Backend::completeTierByHand(qint64 subjectId) {
    const bool ok = m_store.completeTierByHand(subjectId);
    bump();
    return ok;
}

// --------------------------------------------------------------------- tests

QVariantList Backend::startTest(qint64 subjectId, int tier) const {
    QVariantList out;
    for (const auto &v : m_store.questions(subjectId, tier)) {
        QVariantMap q = v.toMap();
        QVariantList options = q.value("options").toList();
        std::shuffle(options.begin(), options.end(), *QRandomGenerator::global());
        out << QVariantMap{{"index", q.value("position")}, {"kind", q.value("kind")}, {"prompt", q.value("prompt")},
                           {"options", options}};
    }
    return out;
}

QString Backend::submitTest(qint64 subjectId, int tier, const QVariantList &responses) {
    const QString token = QStringLiteral("t%1").arg(++m_tokens);
    PendingTest test{subjectId, tier, {}};
    QVariantList shortItems;
    const QVariantList questions = m_store.questions(subjectId, tier);
    for (int i = 0; i < questions.size(); ++i) {
        const QVariantMap q = questions.at(i).toMap();
        const QString response = responses.value(i).toString().trimmed();
        QVariantMap item{{"index", q.value("position")}, {"kind", q.value("kind")}, {"prompt", q.value("prompt")},
                         {"response", response}, {"answer", q.value("answer")}, {"marking", q.value("marking")}};
        if (q.value("kind") == "choice") {
            item.insert("score", response == q.value("answer").toString() ? 1.0 : 0.0);
            item.insert("feedback", q.value("marking"));
        } else if (response.isEmpty()) {
            item.insert("score", 0.0);
            item.insert("feedback", tr("No answer given."));
        } else {
            shortItems << item;
        }
        test.items << item;
    }
    m_tests.insert(token, test);
    if (shortItems.isEmpty()) {
        // Queued, so the caller has the token before the result arrives.
        QMetaObject::invokeMethod(this, [this, token] { finishTest(token); }, Qt::QueuedConnection);
    } else if (!m_ai.mark(token, subjectId, shortItems)) {
        // Sensitive subject or no key: the learner marks the written answers.
        QMetaObject::invokeMethod(this, [this, token] {
            emit testMarked(token, {{"ok", true}, {"token", token}, {"selfMark", true}, {"items", m_tests.value(token).items}});
        }, Qt::QueuedConnection);
    }
    return token;
}

QVariantMap Backend::finishSelfMarked(const QString &token, const QVariantMap &selfScores) {
    if (!m_tests.contains(token))
        return {};
    PendingTest &test = m_tests[token];
    for (auto &iv : test.items) {
        QVariantMap item = iv.toMap();
        const QString key = item.value("index").toString();
        if (item.value("kind") == "short" && !item.contains("score")) {
            item.insert("score", selfScores.value(key).toDouble() > 0 ? 1.0 : 0.0);
            item.insert("feedback", tr("Marked by you against the model answer."));
            iv = item;
        }
    }
    QVariantMap result;
    auto conn = std::make_shared<QMetaObject::Connection>();
    *conn = connect(this, &Backend::testMarked, this, [&result, token, conn](const QString &t, const QVariantMap &r) {
        if (t == token) {
            result = r;
            disconnect(*conn);
        }
    });
    finishTest(token);
    return result;
}

void Backend::finishTest(const QString &token) {
    const PendingTest test = m_tests.take(token);
    double total = 0;
    QJsonArray details;
    for (const auto &iv : test.items) {
        const QVariantMap item = iv.toMap();
        total += item.value("score").toDouble();
        details.append(QJsonObject{{"index", item.value("index").toInt()}, {"score", item.value("score").toDouble()},
                                   {"response", item.value("response").toString().left(4000)}});
    }
    const double score = test.items.isEmpty() ? 0 : total / test.items.size();
    const bool passed = score + 1e-9 >= kPassMark;
    const int before = m_store.subject(test.subjectId).value("tier").toInt();
    const int after = m_store.recordAttempt(test.subjectId, test.tier, std::round(score * 1000) / 10, passed, details);
    bump();
    emit testMarked(token, {{"ok", true}, {"token", token}, {"selfMark", false}, {"items", test.items},
                            {"score", score}, {"passed", passed}, {"tier", test.tier},
                            {"movedUp", after > before}, {"newTier", after}});
}

// ---------------------------------------------------------------- flashcards

QVariantList Backend::dueCards() const { return m_store.dueCards(QDateTime::currentDateTime()); }
int Backend::dueCount() const { return m_store.dueCount(QDateTime::currentDateTime()); }

QVariantMap Backend::rateCard(qint64 cardId, int rating) {
    const Fsrs::Card next = Fsrs::review(m_store.card(cardId), Fsrs::Rating(std::clamp(rating, 1, 4)), QDateTime::currentDateTime());
    m_store.saveCard(cardId, next);
    bump();
    return {{"due", next.due.toLocalTime()}, {"days", qMax(0, int(QDateTime::currentDateTime().daysTo(next.due)))}};
}

void Backend::addCard(qint64 subjectId, const QString &front, const QString &back) {
    const int tier = std::min(5, m_store.subject(subjectId).value("tier").toInt());
    m_store.addCard(subjectId, tier, front, back);
    bump();
}

// ---------------------------------------------------- sessions and the record

void Backend::logSession(qint64 subjectId, int tier, int minutes, const QString &reflection) {
    if (minutes <= 0)
        return;
    m_store.addSession(subjectId, tier, QDateTime::currentDateTime().addSecs(-60 * minutes), minutes, reflection);
    bump();
}

QVariantMap Backend::today() const {
    const QDate day = QDate::currentDate();
    QVariantMap m{{"minutes", m_store.minutesOn(day)}, {"goal", dailyGoal()}, {"streak", m_store.streak(day)},
                  {"due", dueCount()}, {"inbox", inboxCount()}, {"history", m_store.history(14)}};
    // Continue with the subject studied most recently, else the newest one.
    QVariantList active = m_store.subjects("active");
    std::stable_sort(active.begin(), active.end(), [](const QVariant &a, const QVariant &b) {
        const QString la = a.toMap().value("last_studied").toString(), lb = b.toMap().value("last_studied").toString();
        if (la != lb)
            return la > lb;
        return a.toMap().value("updated").toString() > b.toMap().value("updated").toString();
    });
    QVariantList open;
    for (const auto &v : active)
        if (!v.toMap().value("complete").toBool())
            open << v;
    m.insert("continue", open.value(0));
    m.insert("next", open.mid(1, 4));
    return m;
}

QVariantList Backend::record() const { return m_store.record(); }
QVariantMap Backend::totals() const { return m_store.totals(); }

namespace {
QString csvField(QString s) {
    // A leading = + - @ would run as a formula in a spreadsheet.
    if (!s.isEmpty() && QStringLiteral("=+-@").contains(s.at(0)))
        s.prepend('\'');
    if (s.contains(',') || s.contains('"') || s.contains('\n')) {
        s.replace('"', "\"\"");
        s = '"' + s + '"';
    }
    return s;
}
QString localTime(const QString &iso) {
    return QDateTime::fromString(iso, Qt::ISODate).toLocalTime().toString("yyyy-MM-dd HH:mm");
}
} // namespace

bool Backend::exportCsv(const QString &path, QString *error) const {
    QSaveFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Text)) {
        if (error)
            *error = f.errorString();
        return false;
    }
    QStringList lines{"Date,Activity,Subject,Tier,Minutes,Score %,Reflection"};
    for (const auto &v : record()) {
        const QVariantMap r = v.toMap();
        lines << QStringList{localTime(r.value("at").toString()), r.value("kind").toString(), csvField(r.value("subject").toString()),
                             r.value("tierName").toString(), r.value("minutes").isNull() ? QString() : r.value("minutes").toString(),
                             r.value("score").isNull() ? QString() : r.value("score").toString(),
                             csvField(r.value("detail").toString())}
                     .join(',');
    }
    f.write(lines.join('\n').toUtf8() + '\n');
    if (!f.commit()) {
        if (error)
            *error = f.errorString();
        return false;
    }
    return true;
}

bool Backend::exportPdf(const QString &path, QString *error) const {
    const QVariantMap t = totals();
    QString html = QStringLiteral("<h1>Learning record</h1><p>Exported %1 from Primer.</p>"
                                  "<p><b>%2</b> hours of study in <b>%3</b> sessions · <b>%4</b> tiers passed from %5 test attempts · %6 active subjects</p>")
                       .arg(QDate::currentDate().toString("d MMMM yyyy"))
                       .arg(t.value("minutes").toInt() / 60.0, 0, 'f', 1)
                       .arg(t.value("sessions").toInt())
                       .arg(t.value("tiersPassed").toInt())
                       .arg(t.value("attempts").toInt())
                       .arg(t.value("subjects").toInt());
    html += "<h2>Subjects</h2><table border='1' cellspacing='0' cellpadding='4' width='100%'>"
            "<tr><th align='left'>Subject</th><th align='left'>Area</th><th align='left'>Tier reached</th><th align='right'>Minutes</th></tr>";
    for (const QString &status : {QStringLiteral("active"), QStringLiteral("archived")})
        for (const auto &v : m_store.subjects(status)) {
            const QVariantMap s = m_store.subject(v.toMap().value("id").toLongLong());
            const int tier = s.value("tier").toInt();
            const QString reached = tier > 5 ? tr("All five passed") : tier == 1 ? tr("Working on Aware")
                                             : tr("%1 passed").arg(Store::tierNames().at(tier - 2));
            html += QStringLiteral("<tr><td>%1</td><td>%2</td><td>%3</td><td align='right'>%4</td></tr>")
                        .arg(s.value("title").toString().toHtmlEscaped(), s.value("domain").toString().toHtmlEscaped(), reached)
                        .arg(s.value("minutes").toInt());
        }
    html += "</table><h2>Activity</h2><table border='1' cellspacing='0' cellpadding='4' width='100%'>"
            "<tr><th align='left'>Date</th><th align='left'>Activity</th><th align='left'>Subject</th><th align='left'>Tier</th>"
            "<th align='right'>Minutes</th><th align='right'>Score</th></tr>";
    for (const auto &v : record()) {
        const QVariantMap r = v.toMap();
        html += QStringLiteral("<tr><td>%1</td><td>%2</td><td>%3</td><td>%4</td><td align='right'>%5</td><td align='right'>%6</td></tr>")
                    .arg(localTime(r.value("at").toString()), r.value("kind").toString(),
                         r.value("subject").toString().toHtmlEscaped(), r.value("tierName").toString(),
                         r.value("minutes").isNull() ? QString() : r.value("minutes").toString(),
                         r.value("score").isNull() ? QString() : r.value("score").toString() + "%");
    }
    html += "</table>";

    const QString temp = path + ".part";
    {
        QPdfWriter writer(temp);
        writer.setPageSize(QPageSize(QPageSize::A4));
        writer.setResolution(96);
        writer.setPageMargins(QMarginsF(15, 15, 15, 15), QPageLayout::Millimeter);
        writer.setTitle(tr("Learning record"));
        writer.setCreator("Primer");
        QTextDocument doc;
        doc.setDefaultStyleSheet("body { font-size: 10pt; } h1 { font-size: 18pt; } h2 { font-size: 13pt; margin-top: 14px; }"
                                 " th { background: #eeeeee; }");
        doc.setHtml(html);
        doc.setPageSize(writer.pageLayout().paintRectPixels(writer.resolution()).size());
        doc.print(&writer);
    }
    QFile::remove(path);
    if (!QFile::rename(temp, path)) {
        if (error)
            *error = tr("Couldn't write %1").arg(path);
        return false;
    }
    return true;
}

QString Backend::exportRecord(const QString &format) {
    QString dir = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
    if (dir.isEmpty() || !QDir().mkpath(dir))
        dir = QDir::homePath();
    const QString path = QDir(dir).filePath(QStringLiteral("primer-learning-record-%1.%2")
                                                .arg(QDate::currentDate().toString(Qt::ISODate), format == "pdf" ? "pdf" : "csv"));
    QString error;
    const bool ok = format == "pdf" ? exportPdf(path, &error) : exportCsv(path, &error);
    if (!ok) {
        emit toast(error, true);
        return {};
    }
    emit toast(tr("Saved %1").arg(path), false);
    return path;
}

QVariantList Backend::markdownBlocks(const QString &markdown) const { return Markdown::blocks(markdown); }

QString Backend::inlineHtml(const QString &text, const QString &codeBackground, const QString &codeColor,
                            const QString &monoFont) const {
    return Markdown::inlineHtml(text, codeBackground, codeColor, monoFont);
}

void Backend::copyText(const QString &text) const {
    if (auto *clipboard = QGuiApplication::clipboard())
        clipboard->setText(text);
}

QVariantMap Backend::previewRatings(qint64 cardId) const {
    const QDateTime now = QDateTime::currentDateTime();
    const Fsrs::Card card = m_store.card(cardId);
    QVariantMap out;
    for (int r = 1; r <= 4; ++r)
        out.insert(QString::number(r), qMax(0, int(now.daysTo(Fsrs::review(card, Fsrs::Rating(r), now).due))));
    return out;
}

QVariantMap Backend::aiUsage() const { return m_store.aiUsage(QDate::currentDate()); }

QString Backend::digest() const {
    QStringList parts;
    const int due = dueCount();
    if (due)
        parts << tr("%n cards to review", "", due);
    const int inbox = inboxCount();
    if (inbox)
        parts << tr("%n in your inbox", "", inbox);
    const int yesterday = m_store.minutesOn(QDate::currentDate().addDays(-1));
    parts << (yesterday ? tr("%1 min studied yesterday").arg(yesterday) : tr("No study yesterday"));
    const int streak = m_store.streak(QDate::currentDate());
    if (streak > 1)
        parts << tr("%1-day streak").arg(streak);
    return parts.join(" · ");
}
