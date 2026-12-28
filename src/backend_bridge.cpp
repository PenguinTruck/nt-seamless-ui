#include "backend_bridge.h"

#include <QApplication>
#include <QClipboard>
#include <QCoreApplication>
#include <QDir>
#include <QFileDialog>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImage>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QTimer>

BackendBridge::BackendBridge(bool darkPalette, const QString &screenshotDir, QObject *parent)
    : QObject(parent)
    , m_darkPalette(darkPalette)
    , m_screenshotDir(screenshotDir)
    , m_bottleBin(findBottleBin())
{
    m_proc = new QProcess(this);
    connect(m_proc, &QProcess::readyReadStandardOutput, this, &BackendBridge::onReadyReadStdout);
    connect(m_proc, &QProcess::readyReadStandardError, this, &BackendBridge::onReadyReadStderr);
    connect(m_proc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
            this, &BackendBridge::onProcessFinished);
    ensureProcess();
}

BackendBridge::~BackendBridge() {
    m_shuttingDown = true;
    if (m_proc && m_proc->state() != QProcess::NotRunning) {
        m_proc->closeWriteChannel();
        if (!m_proc->waitForFinished(1200)) {
            m_proc->terminate();
            if (!m_proc->waitForFinished(800)) {
                m_proc->kill();
            }
        }
    }
}

QString BackendBridge::findBottleBin() const {
    const QString envDir = qEnvironmentVariable("NT_SEAMLESS_DIR");
    QStringList cands;
    if (!envDir.isEmpty()) {
        cands << QDir(envDir).filePath("nt-bottle");
    }
    const QString appDir = QCoreApplication::applicationDirPath();
    cands << QDir(appDir).filePath("../nt-bottle")
          << QDir(appDir).filePath("../../nt-bottle")
          << QDir(appDir).filePath("../../../nt-bottle")
          << QDir(appDir).filePath("../../nt-seamless/nt-bottle")
          << QDir(appDir).filePath("../../../nt-seamless/nt-bottle");

    const QString cwd = QDir::currentPath();
    cands << QDir(cwd).filePath("nt-bottle")
          << QDir(cwd).filePath("../nt-bottle")
          << QDir(cwd).filePath("../nt-seamless/nt-bottle");

    for (const QString &c : cands) {
        QFileInfo fi(c);
        if (fi.isFile() && fi.isExecutable()) {
            return fi.canonicalFilePath();
        }
    }
    const QString inPath = QStandardPaths::findExecutable("nt-bottle");
    if (!inPath.isEmpty()) {
        return inPath;
    }
    return QStringLiteral("nt-bottle");
}

bool BackendBridge::isRpcAlive() const {
    return m_proc && m_proc->state() == QProcess::Running;
}

void BackendBridge::ensureProcess() {
    if (m_shuttingDown || !m_proc) return;
    if (m_proc->state() != QProcess::NotRunning) return;
    m_proc->start(m_bottleBin, {QStringLiteral("--rpc")});
    if (m_proc->waitForStarted(3000)) {
        emit rpcAliveChanged();
    } else {
        emit logReceived(QStringLiteral("無法啟動後端 RPC: %1 (%2)").arg(m_bottleBin, m_proc->errorString()));
    }
}

int BackendBridge::call(const QString &method, const QVariantMap &params) {
    ensureProcess();
    const int id = m_nextId++;
    if (!isRpcAlive()) {
        QTimer::singleShot(0, this, [this, id]() {
            emit rpcFinished(id, QVariant(), QStringLiteral("後端 nt-bottle --rpc 未啟動"));
        });
        return id;
    }
    QJsonObject req;
    req.insert(QStringLiteral("id"), id);
    req.insert(QStringLiteral("method"), method);
    req.insert(QStringLiteral("params"), QJsonObject::fromVariantMap(params));
    QByteArray line = QJsonDocument(req).toJson(QJsonDocument::Compact);
    line.append('\n');
    m_proc->write(line);
    return id;
}

void BackendBridge::onReadyReadStdout() {
    m_stdoutBuf.append(m_proc->readAllStandardOutput());
    while (true) {
        const int nl = m_stdoutBuf.indexOf('\n');
        if (nl < 0) break;
        const QByteArray line = m_stdoutBuf.left(nl).trimmed();
        m_stdoutBuf.remove(0, nl + 1);
        if (line.isEmpty()) continue;

        QJsonParseError err{};
        const QJsonDocument doc = QJsonDocument::fromJson(line, &err);
        if (err.error != QJsonParseError::NoError || !doc.isObject()) {
            emit logReceived(QString::fromUtf8(line));
            continue;
        }
        const QJsonObject obj = doc.object();
        if (obj.value(QStringLiteral("event")).toString() == QStringLiteral("log")) {
            emit logReceived(obj.value(QStringLiteral("message")).toString());
            continue;
        }
        const int id = obj.value(QStringLiteral("id")).toInt(-1);
        if (obj.contains(QStringLiteral("error")) && !obj.value(QStringLiteral("error")).isNull()) {
            emit rpcFinished(id, QVariant(), obj.value(QStringLiteral("error")).toString());
        } else {
            emit rpcFinished(id, obj.value(QStringLiteral("result")).toVariant(), QString());
        }
    }
}

void BackendBridge::onReadyReadStderr() {
    const QByteArray data = m_proc->readAllStandardError();
    const QString text = QString::fromUtf8(data).trimmed();
    if (!text.isEmpty()) {
        for (const QString &ln : text.split('\n')) {
            if (!ln.trimmed().isEmpty()) {
                emit logReceived(ln.trimmed());
            }
        }
    }
}

void BackendBridge::onProcessFinished(int exitCode, QProcess::ExitStatus status) {
    Q_UNUSED(status);
    emit rpcAliveChanged();
    if (!m_shuttingDown) {
        emit logReceived(QStringLiteral("nt-bottle --rpc 已結束 (code=%1)，將在下次請求時自動重啟").arg(exitCode));
    }
}

QString BackendBridge::pickOpenFile(const QString &title, const QString &dir, const QString &filter) {
    return QFileDialog::getOpenFileName(nullptr, title, dir, filter);
}

QString BackendBridge::pickSaveFile(const QString &title, const QString &dir, const QString &filter) {
    return QFileDialog::getSaveFileName(nullptr, title, dir, filter);
}

void BackendBridge::openFolder(const QString &path) {
    if (path.isEmpty()) return;
    QProcess::startDetached(QStringLiteral("xdg-open"), {path});
}

void BackendBridge::copyText(const QString &text) {
    if (auto *cb = QGuiApplication::clipboard()) {
        cb->setText(text);
    }
}

bool BackendBridge::grabWindowToPng(QQuickWindow *window, const QString &outPath) {
    if (!window) return false;
    QFileInfo fi(outPath);
    QDir().mkpath(fi.absolutePath());
    const QImage img = window->grabWindow();
    if (img.isNull()) return false;
    return img.save(outPath, "PNG");
}

void BackendBridge::quitApp(int exitCode) {
    QCoreApplication::exit(exitCode);
}

QString BackendBridge::humanSize(double nbytes) const {
    static const char *units[] = {"B", "KiB", "MiB", "GiB", "TiB"};
    double val = nbytes < 0 ? 0 : nbytes;
    int u = 0;
    while (val >= 1024.0 && u < 4) {
        val /= 1024.0;
        u++;
    }
    if (u == 0) return QStringLiteral("%1 B").arg(static_cast<qint64>(val));
    return QStringLiteral("%1 %2").arg(QString::number(val, 'f', 1), QLatin1String(units[u]));
}
