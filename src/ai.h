#pragma once

#include <QHash>
#include <QJsonArray>
#include <QJsonObject>
#include <QObject>
#include <QVariantMap>

class Store;
class QNetworkAccessManager;
class QNetworkReply;

// Primer's connection to Anthropic's Claude API.
//
// Three jobs:
//   1. Build a subject from a captured term: a definition, five tiers of
//      material, a test per tier and starter flashcards (one request, JSON
//      schema output).
//   2. Find resources for each tier: YouTube videos, official docs and
//      articles, using the API's web search tool so links come from real
//      search results rather than memory. Every link is then checked from
//      this computer before it's saved (see LinkCheck).
//   3. Mark short written answers against the model answer.
//
// Safeguards:
//   - Anything flagged sensitive is never sent. The check is here, at the
//     last point before the network, not only in the interface.
//   - The API key belongs to Primer alone. It's kept in the desktop keyring
//     under service "primer" and read from nowhere else: not from
//     ANTHROPIC_API_KEY, not from other tools' settings. It is never logged,
//     written to disk by Primer, or put in a URL.
//   - Requests go only to api.anthropic.com over TLS. Captured text is sent
//     as data inside tags, and the model is told to treat it as such.
//   - The model has no tools that act on this computer; its output is data,
//     validated before it's stored.
class Ai : public QObject {
    Q_OBJECT
    Q_PROPERTY(int busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool keyStored READ keyStored NOTIFY keyChanged)

public:
    explicit Ai(Store &store, QObject *parent = nullptr);

    int busy() const { return m_busy; }
    bool keyStored() const;

    Q_INVOKABLE bool saveKey(const QString &key);
    Q_INVOKABLE bool removeKey();

    // Starts building a subject from a capture. Returns false, with the
    // reason in the capture's error, if it can't start (sensitive, no key).
    bool build(qint64 captureId);
    // Marks short answers. `items` is [{index, prompt, answer, marking, response}].
    // Emits marked(token, {ok, error, results: [{index, score, feedback}]}).
    bool mark(const QString &token, qint64 subjectId, const QVariantList &items);

    // ---- pure parts, public for tests ----
    static QStringList domains();
    static QJsonObject subjectSchema();
    static QJsonObject markingSchema();
    static QJsonObject resourcesTool();
    static QJsonObject buildBody(const QString &term, const QString &context);
    // At most kMaxSearches web searches per build, across any resumed turns:
    // search results are most of a build's cost.
    static constexpr int kMaxSearches = 5;
    static QJsonObject resourcesBody(const QJsonObject &subject, int searchesLeft = kMaxSearches);
    static QJsonObject markingBody(const QString &title, const QVariantList &items);
    // Checks a built subject has what Primer needs (five tiers, a test in
    // each, answers that match an option). Returns an error or "".
    static QString validateSubject(const QJsonObject &subject);
    // The JSON text of a structured reply, or an error.
    static QString replyText(const QJsonObject &response, QString *error);
    // Resources from a save_resources tool call: well-formed http(s) URLs on
    // tiers 1-5, at most six per tier, no duplicates.
    static QJsonArray resourcesFromReply(const QJsonObject &response);
    // The URL without tracking parameters (utm_*, si, fbclid…); YouTube links
    // keep only the video, playlist and start time.
    static QUrl cleanUrl(const QUrl &url);
    static int searchesUsed(const QJsonObject &response);

    static constexpr const char *kModel = "claude-opus-5-5";
    static constexpr const char *kEndpoint = "https://api.anthropic.com/v1/messages";

signals:
    void busyChanged();
    void keyChanged();
    // A capture's build moved on: status is building, ready or failed.
    void buildProgress(qint64 captureId, const QString &step);
    void buildFinished(qint64 captureId, qint64 subjectId, const QString &error);
    void marked(const QString &token, const QVariantMap &result);

private:
    QString apiKey() const;
    QNetworkReply *post(const QJsonObject &body);
    void findResources(qint64 captureId, qint64 subjectId, const QJsonObject &subject, QJsonArray messages, int round, int searched);
    void finishBuild(qint64 captureId, qint64 subjectId, const QString &error);
    void setBusy(int delta);

    Store &m_store;
    QNetworkAccessManager *m_net;
    int m_busy = 0;
    mutable int m_keyState = -1;   // -1 unknown, 0 none, 1 stored
};

// Checks that links work before Primer shows them. YouTube links are checked
// through YouTube's oEmbed endpoint, because a watch page answers 200 even
// for a video that doesn't exist. Other links get a GET that stops at the
// headers.
class LinkCheck : public QObject {
    Q_OBJECT
public:
    enum Result { Ok, Unverified, Broken };
    LinkCheck(QNetworkAccessManager *net, QObject *parent = nullptr);
    // Checks every resource's url; emits done with each one given a
    // check_status of ok or unverified. Broken links are left out.
    void run(const QJsonArray &resources);
    static Result classify(int httpStatus, int networkError);
    static bool isYouTube(const QUrl &url);

signals:
    void done(const QJsonArray &kept, int dropped);

private:
    void finishOne(int index, Result result, const QString &title = {});
    QNetworkAccessManager *m_net;
    QJsonArray m_resources;
    QHash<int, Result> m_results;
    QHash<int, QString> m_titles;
    int m_pending = 0;
};
