#include "providers.h"

#include <QDir>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QPointer>
#include <QProcess>
#include <QProcessEnvironment>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>

namespace providers {

namespace {

// Long enough for a slow local model to write a whole subject.
constexpr int kTimeoutMs = 30 * 60 * 1000;

QString schemaInstruction(const QJsonObject &schema) {
    return QStringLiteral("\n\nReply with only one JSON object that matches this JSON Schema, with no other text:\n")
           + QString::fromUtf8(QJsonDocument(schema).toJson(QJsonDocument::Compact));
}

QString httpError(int http, const QJsonObject &json, QNetworkReply *reply, const QString &host) {
    QString message = json.value("error").toObject().value("message").toString();
    if (message.isEmpty())
        message = json.value("error").toString();   // some servers send a plain string
    if (http == 401 || http == 403)
        return QObject::tr("The server at %1 didn't accept the API key. Check it in Settings.").arg(host);
    if (http == 429)
        return QObject::tr("Too many requests, or the account's limit was reached. Try again later.");
    if (http == 0)
        return QObject::tr("Couldn't reach %1: %2. If it's a local model, is its server running?").arg(host, reply->errorString());
    if (http == 404 && message.isEmpty())
        message = QObject::tr("not found. Check the server address and model name");
    if (message.isEmpty())
        message = reply->errorString();
    return QObject::tr("The request failed (%1): %2").arg(http).arg(message.left(300));
}

} // namespace

// ============================================================ Claude Code

QString claudeCodePath() {
    const QString onPath = QStandardPaths::findExecutable("claude");
    if (!onPath.isEmpty())
        return onPath;
    const QString home = QDir::homePath();
    return QStandardPaths::findExecutable("claude", {home + "/.local/bin", home + "/.claude/local", home + "/.npm-global/bin",
                                                     home + "/.bun/bin", "/usr/local/bin", "/opt/homebrew/bin"});
}

QStringList claudeCodeArgs(const QString &model, const StructuredRequest &request) {
    // Print mode, one JSON result, nothing saved as a session. The prompt
    // goes on stdin. No tools act on this computer: the only one ever allowed
    // is web search, for finding resources.
    QStringList args{"-p", "--output-format", "json", "--no-session-persistence",
                     "--system-prompt", request.system,
                     "--json-schema", QString::fromUtf8(QJsonDocument(request.schema).toJson(QJsonDocument::Compact)),
                     "--tools", request.webSearch ? QStringLiteral("WebSearch") : QString()};
    if (request.webSearch)
        args << "--allowedTools" << "WebSearch";
    if (!model.trimmed().isEmpty())
        args << "--model" << model.trimmed();
    if (!request.effort.isEmpty())
        args << "--effort" << request.effort;
    return args;
}

StructuredReply parseClaudeCodeReply(const QByteArray &output, int exitCode, const QByteArray &errors) {
    StructuredReply r;
    const QJsonObject json = QJsonDocument::fromJson(output.trimmed()).object();
    if (json.isEmpty()) {
        const QString detail = QString::fromUtf8(errors.isEmpty() ? output : errors).trimmed().left(300);
        r.error = QObject::tr("Claude Code didn't give a result (exit %1). %2").arg(exitCode).arg(detail);
        return r;
    }
    const QJsonObject usage = json.value("usage").toObject();
    r.inputTokens = usage.value("input_tokens").toInt() + usage.value("cache_creation_input_tokens").toInt()
                    + usage.value("cache_read_input_tokens").toInt();
    r.outputTokens = usage.value("output_tokens").toInt();
    r.searches = usage.value("server_tool_use").toObject().value("web_search_requests").toInt();
    if (json.value("is_error").toBool() || json.value("subtype").toString() != "success") {
        QString why = json.value("result").toString().trimmed();
        if (why.isEmpty())
            why = json.value("subtype").toString();
        if (why.contains("login", Qt::CaseInsensitive) || why.contains("logged in", Qt::CaseInsensitive))
            why += QObject::tr(" Run `claude` in a terminal and sign in, then try again.");
        r.error = QObject::tr("Claude Code: %1").arg(why.left(400));
        return r;
    }
    r.data = json.value("structured_output").toObject();
    if (r.data.isEmpty())
        r.data = extractJson(json.value("result").toString());
    if (r.data.isEmpty())
        r.error = QObject::tr("Claude Code's reply wasn't in the expected format. Press Build to try again.");
    else
        r.http = 200;
    return r;
}

void runClaudeCode(const QString &model, const StructuredRequest &request, QObject *context, ReplyHandler done) {
    const QString program = claudeCodePath();
    if (program.isEmpty()) {
        done({{}, QObject::tr("Claude Code isn't installed, or Primer can't find the `claude` command.")});
        return;
    }
    auto *process = new QProcess(context);
    // Use the Claude plan Claude Code is signed in to, never an API key that
    // happens to be in the environment, and run away from any project folder.
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.remove("ANTHROPIC_API_KEY");
    env.remove("ANTHROPIC_AUTH_TOKEN");
    process->setProcessEnvironment(env);
    process->setWorkingDirectory(QDir::tempPath());
    auto *timeout = new QTimer(process);
    timeout->setSingleShot(true);
    QObject::connect(timeout, &QTimer::timeout, process, [process] { process->kill(); });
    QObject::connect(process, &QProcess::finished, context, [process, done](int code, QProcess::ExitStatus status) {
        process->deleteLater();
        StructuredReply r = parseClaudeCodeReply(process->readAllStandardOutput(), code, process->readAllStandardError());
        if (status != QProcess::NormalExit && r.error.isEmpty())
            r.error = QObject::tr("Claude Code stopped before it finished.");
        done(r);
    });
    QObject::connect(process, &QProcess::errorOccurred, context, [process, done](QProcess::ProcessError e) {
        if (e != QProcess::FailedToStart)
            return;   // other errors end in finished()
        process->deleteLater();
        done({{}, QObject::tr("Couldn't start Claude Code: %1").arg(process->errorString())});
    });
    process->start(program, claudeCodeArgs(model, request));
    process->write(request.user.toUtf8());
    process->closeWriteChannel();
    timeout->start(kTimeoutMs);
}

// ====================================================== OpenAI-compatible

QString normaliseBaseUrl(const QString &url) {
    QString u = url.trimmed();
    while (u.endsWith('/'))
        u.chop(1);
    if (u.endsWith("/chat/completions"))
        u.chop(int(qstrlen("/chat/completions")));
    const QUrl parsed(u, QUrl::StrictMode);
    if (!parsed.isValid() || parsed.host().isEmpty() || (parsed.scheme() != "https" && parsed.scheme() != "http"))
        return {};
    return u;
}

QJsonObject openAiBody(const QString &model, const StructuredRequest &request, bool schemaFormat) {
    // The schema is in the system prompt as well, for servers that ignore
    // response_format or are retried without it.
    QJsonObject body{
        {"model", model},
        {"messages", QJsonArray{QJsonObject{{"role", "system"}, {"content", request.system + schemaInstruction(request.schema)}},
                                QJsonObject{{"role", "user"}, {"content", request.user}}}},
        {"stream", false}};
    if (schemaFormat)
        body.insert("response_format", QJsonObject{{"type", "json_schema"},
                                                   {"json_schema", QJsonObject{{"name", "reply"}, {"strict", true},
                                                                               {"schema", request.schema}}}});
    return body;
}

StructuredReply parseOpenAiReply(const QJsonObject &response) {
    StructuredReply r;
    const QJsonObject usage = response.value("usage").toObject();
    r.inputTokens = usage.value("prompt_tokens").toInt();
    r.outputTokens = usage.value("completion_tokens").toInt();
    const QJsonObject choice = response.value("choices").toArray().at(0).toObject();
    const QJsonObject message = choice.value("message").toObject();
    const QString finish = choice.value("finish_reason").toString();
    if (!message.value("refusal").toString().isEmpty() || finish == "content_filter") {
        r.error = QObject::tr("The model declined this one. Try rewording the term or adding context.");
        return r;
    }
    if (finish == "length") {
        r.error = QObject::tr("The reply was cut off before it finished. A local model may need a longer context "
                              "length (in Ollama, set OLLAMA_CONTEXT_LENGTH to 32768 or more).");
        return r;
    }
    r.data = extractJson(message.value("content").toString());
    if (r.data.isEmpty())
        r.error = QObject::tr("The model's reply wasn't the JSON Primer asked for. Try again, or a larger model.");
    else
        r.http = 200;
    return r;
}

QJsonObject extractJson(const QString &text) {
    QString t = text;
    // Reasoning models may think aloud first.
    t.remove(QRegularExpression("<think>.*?</think>", QRegularExpression::DotMatchesEverythingOption));
    t = t.trimmed();
    const QJsonObject whole = QJsonDocument::fromJson(t.toUtf8()).object();
    if (!whole.isEmpty())
        return whole;
    const qsizetype start = t.indexOf('{');
    const qsizetype end = t.lastIndexOf('}');
    if (start < 0 || end <= start)
        return {};
    return QJsonDocument::fromJson(t.mid(start, end - start + 1).toUtf8()).object();
}

namespace {

QNetworkRequest openAiRequest(const QString &url, const QString &key) {
    QNetworkRequest request{QUrl(url)};
    request.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
    if (!key.isEmpty())
        request.setRawHeader("Authorization", "Bearer " + key.toUtf8());
    request.setTransferTimeout(kTimeoutMs);
    return request;
}

void postOpenAi(QNetworkAccessManager *net, const QString &baseUrl, const QString &key, const QString &model,
                const StructuredRequest &request, bool schemaFormat, QPointer<QObject> context, ReplyHandler done) {
    QNetworkReply *reply = net->post(openAiRequest(baseUrl + "/chat/completions", key),
                                     QJsonDocument(openAiBody(model, request, schemaFormat)).toJson(QJsonDocument::Compact));
    QObject::connect(reply, &QNetworkReply::finished, reply, [=] {
        reply->deleteLater();
        if (!context)
            return;
        const int http = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        const QJsonObject json = QJsonDocument::fromJson(reply->readAll()).object();
        // Servers without structured output refuse response_format; ask again
        // with the schema in the prompt only.
        if (schemaFormat && (http == 400 || http == 422 || http == 501))
            return postOpenAi(net, baseUrl, key, model, request, false, context, done);
        if (http != 200) {
            StructuredReply r;
            r.http = http;
            r.error = httpError(http, json, reply, QUrl(baseUrl).host());
            return done(r);
        }
        done(parseOpenAiReply(json));
    });
}

} // namespace

void runOpenAi(QNetworkAccessManager *net, const QString &baseUrl, const QString &key, const QString &model,
               const StructuredRequest &request, QObject *context, ReplyHandler done) {
    const QString base = normaliseBaseUrl(baseUrl);
    if (base.isEmpty() || model.trimmed().isEmpty()) {
        done({{}, QObject::tr("Set the server address and model in Settings first.")});
        return;
    }
    postOpenAi(net, base, key, model.trimmed(), request, true, context, std::move(done));
}

void listOpenAiModels(QNetworkAccessManager *net, const QString &baseUrl, const QString &key, QObject *context,
                      std::function<void(const QStringList &, const QString &)> done) {
    const QString base = normaliseBaseUrl(baseUrl);
    if (base.isEmpty()) {
        done({}, QObject::tr("That isn't a valid server address."));
        return;
    }
    QNetworkRequest request = openAiRequest(base + "/models", key);
    request.setTransferTimeout(15000);
    QNetworkReply *reply = net->get(request);
    QPointer<QObject> guard(context);
    QObject::connect(reply, &QNetworkReply::finished, reply, [=] {
        reply->deleteLater();
        if (!guard)
            return;
        const int http = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        const QJsonObject json = QJsonDocument::fromJson(reply->readAll()).object();
        if (http != 200)
            return done({}, httpError(http, json, reply, QUrl(base).host()));
        QStringList models;
        for (const auto &m : json.value("data").toArray()) {
            QString id = m.toObject().value("id").toString();
            id.remove(QRegularExpression("^models/"));   // Gemini prefixes its ids
            if (!id.isEmpty())
                models << id;
        }
        models.sort(Qt::CaseInsensitive);
        done(models, models.isEmpty() ? QObject::tr("The server didn't list any models.") : QString());
    });
}

} // namespace providers
