#pragma once

#include <QJsonObject>
#include <QString>
#include <QStringList>
#include <functional>

class QNetworkAccessManager;
class QObject;

// The AI providers other than Claude's own API, which ai.cpp talks to directly.
// Each runs one request whose reply must be a JSON object of a given schema:
//
//   - Claude Code: runs the `claude` command the person has installed and
//     signed in to, so requests use their Claude plan. Primer never sees or
//     stores that sign-in.
//   - OpenAI-compatible: POSTs to {baseUrl}/chat/completions. That covers
//     OpenAI, Gemini, OpenRouter, Groq and the local servers (Ollama,
//     LM Studio, llama.cpp, vLLM).

struct StructuredRequest {
    QString system;
    QString user;
    QJsonObject schema;      // JSON Schema of the reply object
    QString effort;          // low or medium; used by Claude Code
    bool webSearch = false;  // Claude Code only: allow its WebSearch tool
};

struct StructuredReply {
    QJsonObject data;        // the reply, when error is empty
    QString error;
    int inputTokens = 0;
    int outputTokens = 0;
    int searches = 0;
    int http = 0;            // 200 on success; the HTTP status or 0 otherwise
};

using ReplyHandler = std::function<void(const StructuredReply &)>;

namespace providers {

// Where `claude` is installed, or "" when it isn't. Looks on PATH and in the
// usual install folders, since an app started from a launcher may have a
// shorter PATH than a terminal.
QString claudeCodePath();
void runClaudeCode(const QString &model, const StructuredRequest &request, QObject *context, ReplyHandler done);

void runOpenAi(QNetworkAccessManager *net, const QString &baseUrl, const QString &key, const QString &model,
               const StructuredRequest &request, QObject *context, ReplyHandler done);
// Lists the models a server offers (GET {baseUrl}/models).
void listOpenAiModels(QNetworkAccessManager *net, const QString &baseUrl, const QString &key, QObject *context,
                      std::function<void(const QStringList &models, const QString &error)> done);

// ---- pure parts, public for tests ----
QStringList claudeCodeArgs(const QString &model, const StructuredRequest &request);
StructuredReply parseClaudeCodeReply(const QByteArray &output, int exitCode, const QByteArray &errors);
// schemaFormat: ask the server to enforce the schema (response_format). Not
// every server supports it, so a refused request is retried without.
QJsonObject openAiBody(const QString &model, const StructuredRequest &request, bool schemaFormat);
StructuredReply parseOpenAiReply(const QJsonObject &response);
// The first JSON object in a model's text, allowing for ``` fences or a
// sentence around it. Empty when there's none.
QJsonObject extractJson(const QString &text);
// "https://host/v1" from what someone typed: trims spaces and a trailing
// slash or /chat/completions. Empty if it isn't an http(s) URL.
QString normaliseBaseUrl(const QString &url);

} // namespace providers
