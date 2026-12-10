#pragma once

#include <QHash>
#include <QJsonArray>
#include <QJsonObject>
#include <QObject>
#include <QVariantMap>

#include "providers.h"

class Store;
class QNetworkAccessManager;
class QNetworkReply;

// Primer's connection to an AI model. Three providers, one chosen in Settings:
//   - anthropic: Claude's API with a key (the default; requests built here)
//   - claude-code: the person's Claude plan, through the `claude` command
//   - openai: any OpenAI-compatible server: OpenAI, Gemini, OpenRouter,
//     Groq, or a local model in Ollama, LM Studio, llama.cpp or vLLM
// The last two are in providers.cpp.
//
// Three jobs:
//   1. Build a subject from a captured term: a definition, five tiers of
//      material, a test per tier and starter flashcards (one request, JSON
//      schema output).
//   2. Find resources for each tier: YouTube videos, official docs and
//      articles, using web search (Claude's API or Claude Code) so links come
//      from real search results. Other models can't search, so they suggest
//      well-known links from memory. Every link is then checked from this
//      computer before it's saved (see LinkCheck).
//   3. Mark short written answers against the model answer.
//
// Safeguards:
//   - Anything flagged sensitive is never sent. The check is here, at the
//     last point before the network, not only in the interface.
//   - API keys belong to Primer alone. They're kept in the system keychain
//     under service "primer" and read from nowhere else: not from
//     ANTHROPIC_API_KEY, not from other tools' settings. They're never
//     logged, written to disk by Primer, or put in a URL.
//   - Requests go only to the provider chosen in Settings. Captured text is
//     sent as data inside tags, and the model is told to treat it as such.
//   - The model has no tools that act on this computer; its output is data,
//     validated before it's stored.
class Ai : public QObject {
    Q_OBJECT
    Q_PROPERTY(int busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool keyStored READ keyStored NOTIFY keyChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY keyChanged)
    Q_PROPERTY(QString provider READ provider NOTIFY configChanged)
    Q_PROPERTY(QString model READ model NOTIFY configChanged)
    Q_PROPERTY(QString baseUrl READ baseUrl NOTIFY configChanged)
    Q_PROPERTY(QString name READ name NOTIFY configChanged)
    Q_PROPERTY(bool claudeCodeFound READ claudeCodeFound CONSTANT)

public:
    explicit Ai(Store &store, QObject *parent = nullptr);

    int busy() const { return m_busy; }
    // Whether the current provider's key is stored. Local servers need none.
    bool keyStored() const;
    // Whether the current provider is set up enough to send requests.
    bool ready() const;
    QString provider() const;   // anthropic, claude-code or openai
    QString model() const;      // "" means the provider's default
    QString baseUrl() const;    // openai only
    QString name() const;       // for the interface: "Claude", or the model's name
    bool claudeCodeFound() const;

    // Switches provider and saves its model and server address.
    Q_INVOKABLE void configure(const QString &provider, const QString &model, const QString &baseUrl);
    // Switches provider, keeping the model and server last set for it.
    Q_INVOKABLE void setProvider(const QString &provider);
    // Saves or removes the current provider's key.
    Q_INVOKABLE bool saveKey(const QString &key);
    Q_INVOKABLE bool removeKey();
    // Sends a tiny request; emits connectionTested.
    Q_INVOKABLE void testConnection();
    // OpenAI-compatible only: emits modelsListed with what the server offers.
    Q_INVOKABLE void listModels();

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
    static QJsonObject buildBody(const QString &term, const QString &context, const QString &model = kModel);
    // At most kMaxSearches web searches per build, across any resumed turns:
    // search results are most of a build's cost.
    static constexpr int kMaxSearches = 5;
    static QJsonObject resourcesBody(const QJsonObject &subject, int searchesLeft = kMaxSearches, const QString &model = kModel);
    static QJsonObject markingBody(const QString &title, const QVariantList &items, const QString &model = kModel);
    // The same jobs for the other providers, which reply in a schema instead
    // of calling a tool. withSearch: the model can search the web.
    static StructuredRequest buildRequest(const QString &term, const QString &context);
    static StructuredRequest resourcesRequest(const QJsonObject &subject, bool withSearch);
    static StructuredRequest markingRequest(const QString &title, const QVariantList &items);
    // Checks a built subject has what Primer needs (five tiers, a test in
    // each, answers that match an option). Returns an error or "".
    static QString validateSubject(const QJsonObject &subject);
    // The JSON text of a structured reply, or an error.
    static QString replyText(const QJsonObject &response, QString *error);
    // Resources from a save_resources tool call: well-formed http(s) URLs on
    // tiers 1-5, at most six per tier, no duplicates.
    static QJsonArray resourcesFromReply(const QJsonObject &response);
    static QJsonArray cleanResources(const QJsonArray &resources);
    // Marking results from a reply's {results: [...]}, or an error when any
    // of the n answers is missing.
    static QVariantMap markingResult(const QJsonObject &reply, int n);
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
    void configChanged();
    void connectionTested(bool ok, const QString &message);
    void modelsListed(const QStringList &models, const QString &error);

private:
    QString apiKey() const;
    QString keyAccount() const;
    void runStructured(const QString &kind, qint64 subjectId, const StructuredRequest &request, ReplyHandler done);
    void saveSubject(qint64 captureId, const QString &context, const QJsonObject &subject, const QString &error);
    void startResources(qint64 captureId, qint64 subjectId, const QJsonObject &subject);
    void checkAndSave(qint64 captureId, qint64 subjectId, const QJsonArray &found);
    QNetworkReply *post(const QJsonObject &body);
    void findResources(qint64 captureId, qint64 subjectId, const QJsonObject &subject, QJsonArray messages, int round, int searched);
    void finishBuild(qint64 captureId, qint64 subjectId, const QString &error);
    void setBusy(int delta);

    Store &m_store;
    QNetworkAccessManager *m_net;
    int m_busy = 0;
    mutable int m_keyState = -1;   // -1 unknown, 0 none, 1 stored
    bool m_claudeCode = false;   // whether the claude command was found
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
